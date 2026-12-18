"""The three things that can be playing, behind one interface.

    Mpv       YouTube; mpv's playlist is the queue
    Connect   Spotify on another device (phone, speaker): Web API
    Mpris     the Spotify client on this computer: MPRIS (playerctl)

Player picks the active one for each transport command. Every backend has:

    toggle() next() prev() seek(seconds) shuffle() repeat()
    set_volume(v)   True if the backend has its own volume and took it
    queue(limit)    {"tracks", "total", "reorder"}, or None when it has none
"""

from . import mpv as mpvmod, youtube
from .spotify import auth, connect, mpris


def _looping(value):
    return value not in (None, False, "no")


class Mpv:
    def __init__(self, mpv, title_fallback):
        self.mpv = mpv
        self._fallback = title_fallback      # video id -> {"name", "artist"} or None

    def current_uri(self):
        vid = mpvmod.video_id(self.mpv.get("path") or "") or self.mpv.pending
        return f"yt:video:{vid}" if vid else ""

    def status(self):
        pending = self.mpv.pending
        vid = mpvmod.video_id(self.mpv.get("path") or "") or pending
        meta = youtube.meta(vid, self._fallback)
        duration = self.mpv.get("duration") or 0
        loading = bool(pending) or not duration
        title = meta.get("name") or ("" if loading else self.mpv.get("media-title") or "")
        loop = self.mpv.get("loop-playlist")
        return {
            "state": "paused" if self.mpv.get("pause") and not loading else "playing",
            "loading": loading,
            "title": title or "Loading…", "artist": meta.get("artist", ""), "album": "",
            "art_url": youtube.thumb(vid, "hqdefault"),
            "uri": f"yt:video:{vid}" if vid else "",
            "position": self.mpv.get("time-pos") or 0, "duration": duration,
            "shuffle": False, "repeat": _looping(loop), "single": False,
            "source": "yt", "can_reorder": True,
        }

    def toggle(self):
        self.mpv.command("cycle", "pause")

    def next(self):
        pos = self.mpv.get("playlist-pos")
        count = self.mpv.get("playlist-count") or 0
        if pos is not None and pos + 1 < count:
            self.mpv.command("playlist-next")
        else:
            self.mpv.kill()                       # end of the YouTube queue

    def prev(self):
        pos = self.mpv.get("playlist-pos") or 0
        if pos > 0 and (self.mpv.get("time-pos") or 0) < 3:
            self.mpv.command("playlist-prev")
        else:
            self.mpv.command("seek", 0, "absolute")

    def seek(self, seconds):
        self.mpv.command("seek", seconds, "absolute")

    def shuffle(self):
        self.mpv.command("playlist-shuffle")

    def repeat(self):
        self.mpv.set("loop-playlist", "no" if _looping(self.mpv.get("loop-playlist")) else "inf")

    def set_volume(self, v):
        return False

    def queue(self, limit):
        tracks = []
        for i, it in enumerate(self.mpv.playlist()[:limit]):
            vid = mpvmod.video_id(it.get("filename", ""))
            meta = youtube.meta(vid, self._fallback)
            tracks.append({
                "name": meta.get("name") or it.get("title") or it.get("filename", ""),
                "artist": meta.get("artist", ""), "album": "",
                "uri": f"yt:video:{vid}" if vid else "",
                "image": youtube.thumb(vid, "default"), "source": "yt",
                "position": i + 1, "is_current": bool(it.get("current") or it.get("playing")),
            })
        return {"tracks": tracks, "total": len(tracks), "reorder": True}


class Connect:
    """`device`: the remote device in use. `last`: the last pushed status (the
    API has toggles for nothing; each command sends the opposite of it)."""

    def __init__(self, device, last):
        self.id = device["id"]
        self._last = last

    def toggle(self):
        connect.control("pause" if self._last.get("state") == "playing" else "play", self.id)

    def next(self):
        connect.control("next", self.id)

    def prev(self):
        connect.control("previous", self.id)

    def seek(self, seconds):
        connect.control("seek", self.id, position_ms=int(seconds * 1000))

    def shuffle(self):
        connect.set_shuffle(not self._last.get("shuffle"), self.id)

    def repeat(self):
        connect.control("repeat", self.id, state="off" if self._last.get("repeat") else "context")

    def set_volume(self, v):
        connect.control("volume", self.id, volume_percent=v)
        return True

    def queue(self, limit):
        return connect.queue(limit) if auth.player_linked() else None


class Mpris:
    def toggle(self):
        """False when the client has nothing loaded (not running, or idle)."""
        if not mpris.status():
            return False
        mpris.toggle()
        return True

    def next(self):
        mpris.next()

    def prev(self):
        mpris.prev()

    def seek(self, seconds):
        mpris.seek(seconds)

    def shuffle(self):
        mpris.shuffle()

    def repeat(self):
        mpris.repeat()

    def set_volume(self, v):
        return False

    def queue(self, limit):
        return connect.queue(limit) if auth.player_linked() and mpris.status() else None
