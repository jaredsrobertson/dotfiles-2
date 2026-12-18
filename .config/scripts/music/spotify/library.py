"""Spotify library: playlists, search, artist and album pages, likes.

Rows are plain dicts in the panel's format (format_track, format_release).
"""

import re
from concurrent.futures import ThreadPoolExecutor

from ..cache import Expiring
from .auth import SpotifyError, check, player_api, reader_api, user_id

LIKED = "spotify:liked"                 # panel-side URI for Liked Songs


# ── formatting ────────────────────────────────────────────────────────────

def image(images, min_width=60):
    """Smallest image at least min_width wide (lists come largest first)."""
    images = [i for i in (images or []) if i.get("url")]
    if not images:
        return ""
    sized = [i for i in images if (i.get("width") or 0) >= min_width]
    if sized:
        return min(sized, key=lambda i: i["width"])["url"]
    return images[0]["url"]


def format_track(t, position=None):
    album = t.get("album") or {}
    out = {
        "name": t.get("name") or "",
        "artist": ", ".join(a.get("name", "") for a in t.get("artists") or []),
        "album": album.get("name") or "",
        "uri": t.get("uri") or "",
        "duration": int((t.get("duration_ms") or 0) / 1000),
        "image": image(album.get("images")),
        "source": "spotify",
    }
    if position is not None:
        out["position"] = position
    return out


# ── playlists, search (reader token) ──────────────────────────────────────

def playlists():
    uid = user_id()
    status, liked = reader_api("GET", "me/tracks", limit=1)
    out = [{
        "name": "Liked Songs", "uri": LIKED, "owner": "",
        "total": liked.get("total", 0) if status == 200 else 0, "image": "",
    }]
    path, query = "me/playlists", {"limit": 50}
    while path:
        data = check(*reader_api("GET", path, **query), "Spotify playlists")
        for p in data.get("items") or []:
            if not p or not p.get("uri"):
                continue
            owner = p.get("owner") or {}
            name = owner.get("display_name") or ""
            if owner.get("id") == uid or name == owner.get("id"):
                name = ""          # yours, or an unreadable user ID: show nothing
            tracks = p.get("tracks") or p.get("items") or {}
            out.append({
                "name": p.get("name") or "", "uri": p["uri"], "owner": name,
                "total": tracks.get("total", 0), "image": image(p.get("images")),
            })
        path, query = data.get("next"), {}
    return out


_TRACK_FIELDS = "total,items(is_local,track(uri,name,duration_ms,artists(name),album(name,images)))"
_ITEM_FIELDS = "total,items(is_local,item(uri,name,duration_ms,artists(name),album(name,images)))"


def playlist_tracks(uri, offset=0, limit=50):
    if uri == LIKED:
        data = check(*reader_api("GET", "me/tracks", offset=offset, limit=limit),
                      "Liked Songs")
        items = [i.get("track") for i in data.get("items") or []]
    else:
        pid = uri.rsplit(":", 1)[-1]
        status, data = reader_api("GET", f"playlists/{pid}/tracks",
                                  offset=offset, limit=limit, fields=_TRACK_FIELDS)
        if status in (403, 404, 410):     # Spotify's newer /items path
            status, data = reader_api("GET", f"playlists/{pid}/items",
                                      offset=offset, limit=limit, fields=_ITEM_FIELDS)
        check(status, data, "Playlist tracks")
        items = [i.get("track") or i.get("item") for i in data.get("items") or []]
    tracks = [format_track(t, offset + i) for i, t in enumerate(items)
              if t and t.get("uri") and t.get("name")]
    total = data.get("total", 0)
    return {"tracks": tracks, "total": total, "offset": offset,
            "has_more": offset + limit < total}


def _search_raw(query, types, limit):
    status, data = reader_api("GET", "search", q=query, type=types, limit=limit)
    if status == 400 and limit > 10:          # app capped at 10 per type
        return _search_raw(query, types, 10)
    return check(status, data, "Spotify search")


def _norm(text):
    """Lowercase, no punctuation, no version noise ("Remastered 2011", "Live")."""
    text = (text or "").lower()
    text = re.sub(r"\s+-\s+.*(remaster|version|mix|edit|live|mono|stereo).*$", "", text)
    text = re.sub(r"\s*[\(\[][^\)\]]*(remaster|version|live|mono|stereo|deluxe|edition)[^\)\]]*[\)\]]", "", text)
    return re.sub(r"[^\w\s]", "", text).strip()


def _release_tag(album):
    kind = album.get("album_type") or ""
    if kind == "single":
        return "EP" if (album.get("total_tracks") or 1) >= 4 else "Single"
    return {"album": "Album", "compilation": "Compilation"}.get(kind, "Album")


def _year(album):
    return (album.get("release_date") or "")[:4]


def format_release(al):
    """Album / single / EP row for lists."""
    artists = ", ".join(x.get("name", "") for x in al.get("artists") or [])
    tag = _release_tag(al)
    return {"kind": "album", "name": al.get("name") or "", "uri": al.get("uri") or "",
            "tag": tag, "subtitle": " · ".join(x for x in (artists, _year(al)) if x),
            "image": image(al.get("images")), "artist": artists, "album": "",
            "duration": 0, "source": "spotify", "total": al.get("total_tracks") or 0,
            "position": 0, "popularity": 0}


def _track_row(t, position=0):
    return {**format_track(t, position), "kind": "track", "tag": "", "subtitle": "",
            "total": 0, "popularity": t.get("popularity") or 0}


def _match(query, name):
    """How well a result name matches the query: 0..100."""
    q, n = _norm(query), _norm(name)
    if not q or not n:
        return 0
    if n == q:
        return 100
    if n.startswith(q):
        return 75
    words = q.split()
    if all(w in n.split() for w in words):
        return 60
    if all(w in n for w in words):
        return 45
    return 15


def search(query):
    """One list, best first: songs, artists, albums/singles/EPs and playlists
    ranked together by name match, Spotify popularity and Spotify's own order."""
    data = _search_raw(query, "track,artist,album,playlist", 20)
    scored = []

    def add(row, name, rank, count, popularity, kind_bonus=0, extra_text=""):
        match = max(_match(query, name), _match(query, f"{name} {extra_text}") - 15)
        order = 15 * (1 - rank / max(count, 1))          # Spotify's order within its type
        scored.append((match + 0.45 * popularity + order + kind_bonus, row))

    tracks = [t for t in (data.get("tracks") or {}).get("items") or [] if t and t.get("uri")]
    for i, t in enumerate(tracks):
        add(_track_row(t), t.get("name"), i, len(tracks), t.get("popularity") or 0,
            extra_text=" ".join(a.get("name", "") for a in t.get("artists") or []))
    artists = [a for a in (data.get("artists") or {}).get("items") or [] if a and a.get("uri")]
    for i, a in enumerate(artists):
        row = {"kind": "artist", "name": a.get("name") or "", "uri": a["uri"], "tag": "Artist",
               "subtitle": "", "image": image(a.get("images")), "artist": "", "album": "",
               "duration": 0, "source": "spotify", "total": 0, "position": 0,
               "popularity": a.get("popularity") or 0}
        exact = _match(query, a.get("name")) == 100
        add(row, a.get("name"), i, len(artists), a.get("popularity") or 0, 15 if exact else -5)
    albums = [al for al in (data.get("albums") or {}).get("items") or [] if al and al.get("uri")]
    for i, al in enumerate(albums):
        # Search albums carry no popularity: borrow a middle value, Spotify's order decides
        add(format_release(al), al.get("name"), i, len(albums), 40,
            extra_text=" ".join(x.get("name", "") for x in al.get("artists") or []))
    playlists = [p for p in (data.get("playlists") or {}).get("items") or [] if p and p.get("uri")]
    for i, p in enumerate(playlists):
        owner = (p.get("owner") or {}).get("display_name") or ""
        row = {"kind": "playlist", "name": p.get("name") or "", "uri": p["uri"], "tag": "Playlist",
               "subtitle": f"by {owner}" if owner else "", "image": image(p.get("images")),
               "artist": "", "album": "", "duration": 0, "source": "spotify",
               "total": (p.get("tracks") or p.get("items") or {}).get("total", 0),
               "position": 0, "popularity": 0}
        add(row, p.get("name"), i, len(playlists), 25, -10)
    scored.sort(key=lambda x: -x[0])
    return [row for _, row in scored]



# ── artist and album pages ────────────────────────────────────────────────

_pages = Expiring(600)          # uri -> page


def _top_tracks(aid, name):
    """Top 20: Spotify's top tracks (max 10) merged with an artist-filtered search
    (features included), one entry per song, ordered by popularity."""
    found = []
    status, data = reader_api("GET", f"artists/{aid}/top-tracks", market="from_token")
    if status != 200:
        status, data = reader_api("GET", f"artists/{aid}/top-tracks", market="US")
    if status == 200:
        found += data.get("tracks") or []
    offset = 0
    while offset < 75:
        status, data = reader_api("GET", "search", q=f'artist:"{name}"', type="track",
                                  limit=50, offset=offset)
        items = (data.get("tracks") or {}).get("items") or [] if status == 200 else []
        found += [t for t in items if t]
        if len(items) < 20:
            break
        offset += len(items)
    best = {}
    for t in found:
        if not t.get("uri") or not any(a.get("id") == aid for a in t.get("artists") or []):
            continue
        key = _norm(t.get("name"))
        if key not in best or (t.get("popularity") or 0) > (best[key].get("popularity") or 0):
            best[key] = t
    top = sorted(best.values(), key=lambda t: -(t.get("popularity") or 0))[:20]
    return [_track_row(t, i) for i, t in enumerate(top)]


def _releases(aid):
    """Albums, singles, EPs (no compilations or appears-on), newest first, deduplicated."""
    out, seen, path, query = [], set(), f"artists/{aid}/albums", {"include_groups": "album,single", "limit": 50}
    for _ in range(4):
        data = check(*reader_api("GET", path, **query), "Artist releases")
        for al in data.get("items") or []:
            if not al or not al.get("uri"):
                continue
            key = (_norm(al.get("name")), _release_tag(al))
            if key in seen:                       # same release, other market
                continue
            seen.add(key)
            out.append(al)
        path, query = data.get("next"), {}
        if not path:
            break
    out.sort(key=lambda al: al.get("release_date") or "", reverse=True)
    return [format_release(al) for al in out]


def artist_page(uri):
    aid = uri.rsplit(":", 1)[-1]

    def build():
        a = check(*reader_api("GET", f"artists/{aid}"), "Artist")
        return {
            "artist": {"name": a.get("name") or "", "uri": uri,
                       "image": image(a.get("images"), 160)},
            "tracks": _top_tracks(aid, a.get("name") or ""),
            "releases": _releases(aid),
        }
    return _pages.cached(uri, build)


def album_page(uri):
    aid = uri.rsplit(":", 1)[-1]

    def build():
        al = check(*reader_api("GET", f"albums/{aid}"), "Album")
        cover = image(al.get("images"))
        items = list((al.get("tracks") or {}).get("items") or [])
        nxt = (al.get("tracks") or {}).get("next")
        while nxt:
            page = check(*reader_api("GET", nxt), "Album tracks")
            items += page.get("items") or []
            nxt = page.get("next")
        tracks = []
        for i, t in enumerate(x for x in items if x and x.get("uri")):
            row = _track_row({**t, "album": {"name": al.get("name"), "images": al.get("images")}}, i)
            row["image"] = cover
            tracks.append(row)
        artists = al.get("artists") or []
        return {
            "album": {"name": al.get("name") or "", "uri": uri, "tag": _release_tag(al),
                      "artist": ", ".join(x.get("name", "") for x in artists),
                      "artist_uri": (artists[0].get("uri") if artists else "") or "",
                      "year": _year(al), "image": image(al.get("images"), 160),
                      "total": len(tracks)},
            "tracks": tracks,
        }
    return _pages.cached(uri, build)


def track_links(uri):
    """Artists and album of a track, for clickable names under the cover."""
    tid = uri.rsplit(":", 1)[-1]
    t = check(*reader_api("GET", f"tracks/{tid}"), "Track")
    album = t.get("album") or {}
    return {"artists": [{"name": a.get("name", ""), "uri": a.get("uri", "")}
                        for a in t.get("artists") or [] if a.get("uri")],
            "album": {"name": album.get("name", ""), "uri": album.get("uri", "")}}



# ── whole playlist (for filtering) ────────────────────────────────────────

_playlists = Expiring(600)      # uri -> all tracks


def playlist_all(uri):
    def fetch():
        first = playlist_tracks(uri, 0, 50)
        offsets = range(50, first["total"], 50)
        with ThreadPoolExecutor(max_workers=6) as pool:
            pages = list(pool.map(lambda o: playlist_tracks(uri, o, 50)["tracks"], offsets))
        return first["tracks"] + [t for page in pages for t in page]
    return _playlists.cached(uri, fetch)


def playlist_filter(uri, query, limit=300):
    """Tracks of a playlist whose name/artist/album contain every word of query."""
    words = [w for w in query.lower().split() if w]
    tracks = playlist_all(uri)
    if not words:
        return tracks[:limit]
    hits = []
    for t in tracks:
        hay = f"{t['name']} {t['artist']} {t['album']}".lower()
        if all(w in hay for w in words):
            hits.append(t)
            if len(hits) >= limit:
                break
    return hits



# ── likes (player token: user-library-read / -modify) ─────────────────────

_RELOGIN = "Liking needs one re-login: run spotify-connect.py login"


def liked(uri):
    status, data = player_api("GET", "me/library/contains", uris=uri)
    if status in (401, 403):
        raise SpotifyError(_RELOGIN)
    check(status, data, "Spotify library")
    return bool(data[0]) if isinstance(data, list) and data else False


def set_liked(uri, on):
    status, data = player_api("PUT" if on else "DELETE", "me/library", uris=uri)
    if status in (401, 403):
        raise SpotifyError(_RELOGIN)
    check(status, data, "Spotify library")
    _playlists.drop(LIKED)
