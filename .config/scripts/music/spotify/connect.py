"""Spotify playback over the Web API (player token): devices and Spotify
Connect, starting playback, the queue.

Audio plays in the official Spotify client: librespot-based players are refused
decryption keys for this account (librespot #1649).
"""

import socket
import subprocess
import time

from ..mpv import OWN_SCOPE
from .auth import SpotifyError, check, load_auth, player_api, update_auth, user_id
from .library import LIKED, format_track, image

APP_CMD = [*OWN_SCOPE, "spotify-launcher"]
DEVICE_WAIT = 20                        # seconds to wait for a cold-started client


# ── devices ───────────────────────────────────────────────────────────────

def _client_running():
    try:
        return subprocess.run(["pgrep", "-x", "spotify"], capture_output=True).returncode == 0
    except OSError:
        return False


def _find_local(devs):
    """This computer's Spotify device among raw API devices, or None.

    The client names its device after the hostname or the OS ("CachyOS"), so
    the name alone is not enough: the ID is learned and stored in auth.json
    (a single Computer device while the client runs here, or the device that
    appears when the panel starts the client).
    """
    computers = [d for d in devs if d.get("type") == "Computer" and d.get("id")]
    host = socket.gethostname().lower()
    stored = load_auth().get("local_device_id")
    for d in computers:
        if d["id"] == stored:
            return d
    for d in computers:
        if d.get("name", "").lower() == host:
            return d
    if len(computers) == 1 and _client_running():
        update_auth(local_device_id=computers[0]["id"])
        return computers[0]
    return None


def _raw_devices():
    data = check(*player_api("GET", "me/player/devices"), "Spotify devices")
    return data.get("devices") or []


def devices():
    raw = _raw_devices()
    local = _find_local(raw)
    out = []
    for d in raw:
        if not d.get("id"):
            continue
        out.append({
            "id": d["id"], "name": d.get("name") or "", "type": d.get("type") or "",
            "active": bool(d.get("is_active")), "volume": d.get("volume_percent"),
            "local": local is not None and d["id"] == local["id"],
        })
    # This computer first even when the client is closed (it starts on demand).
    if not any(d["local"] for d in out):
        out.insert(0, {"id": "local", "name": socket.gethostname(), "type": "Computer",
                       "active": False, "volume": None, "local": True})
    out.sort(key=lambda d: (not d["local"], d["name"].lower()))
    return out


def is_local_id(device_id):
    stored = load_auth().get("local_device_id")
    return bool(device_id) and device_id == stored


def local_device_id(start=True):
    """ID of this computer's client; starts the client if needed."""
    raw = _raw_devices()
    dev = _find_local(raw)
    if dev:
        return dev["id"]
    if not start:
        return None
    before = {d.get("id") for d in raw}
    try:
        subprocess.Popen(APP_CMD, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         stdin=subprocess.DEVNULL, start_new_session=True)
    except OSError as e:
        raise SpotifyError(f"cannot start Spotify app: {e}")
    deadline = time.time() + DEVICE_WAIT
    while time.time() < deadline:
        time.sleep(1)
        raw = _raw_devices()
        dev = _find_local(raw)
        if dev:
            return dev["id"]
        new = [d for d in raw if d.get("type") == "Computer" and d.get("id") not in before]
        if len(new) == 1:                     # the client we just started
            update_auth(local_device_id=new[0]["id"])
            return new[0]["id"]
    raise SpotifyError("Spotify app did not come online")


def transfer(device_id):
    check(*player_api("PUT", "me/player", {"device_ids": [device_id], "play": True}),
           "Spotify transfer")


def remote_state():
    """me/player as a status dict, or None when no device has a session."""
    status, data = player_api("GET", "me/player", additional_types="track")
    if status == 204 or not data or "device" not in data:
        return None
    check(status, data, "Spotify player")
    item = data.get("item") or {}
    album = item.get("album") or {}
    dev = data.get("device") or {}
    repeat = data.get("repeat_state") or "off"
    return {
        "state": "playing" if data.get("is_playing") else "paused",
        "title": item.get("name") or "",
        "artist": ", ".join(a.get("name", "") for a in item.get("artists") or []),
        "album": album.get("name") or "",
        "art_url": image(album.get("images"), min_width=300),
        "uri": item.get("uri") or "",
        "position": (data.get("progress_ms") or 0) / 1000,
        "duration": (item.get("duration_ms") or 0) / 1000,
        "shuffle": bool(data.get("shuffle_state")),
        "repeat": repeat != "off", "single": repeat == "track",
        "source": "spotify",
        "context": (data.get("context") or {}).get("uri") or "",
        "links": {"artists": [{"name": a.get("name", ""), "uri": a.get("uri", "")}
                              for a in item.get("artists") or [] if a.get("uri")],
                  "album": {"name": album.get("name", ""), "uri": album.get("uri", "")}},
        "device": {"id": dev.get("id") or "", "name": dev.get("name") or "",
                   "type": dev.get("type") or "",
                   "local": dev.get("type") == "Computer" and (
                       is_local_id(dev.get("id")) or
                       (dev.get("name") or "").lower() == socket.gethostname().lower()),
                   "volume": dev.get("volume_percent")},
    }



# ── playback ──────────────────────────────────────────────────────────────

def play(body, device_id, volume=None):
    check(*player_api("PUT", "me/player/play", body, device_id=device_id), "Spotify play")
    if volume is not None:
        # Spotify keeps its own per-device volume, which drifts (seen at 33%):
        # pin it to the panel's music volume.
        player_api("PUT", "me/player/volume", volume_percent=int(volume), device_id=device_id)


def play_context(context_uri, device_id, track_uri=None, index=0, volume=None):
    """Play a playlist/collection from a track; the rest follows natively."""
    if context_uri == LIKED:
        context_uri = f"spotify:user:{user_id()}:collection"
    if context_uri.startswith("spotify:artist:"):       # artists take no offset
        play({"context_uri": context_uri}, device_id, volume)
        return
    offset = {"uri": track_uri} if track_uri else {"position": index}
    try:
        play({"context_uri": context_uri, "offset": offset}, device_id, volume)
    except SpotifyError:
        if not track_uri:
            raise
        # Track URI not found in the context (relinked track): use the index.
        play({"context_uri": context_uri, "offset": {"position": index}}, device_id, volume)


def play_uris(uris, index, device_id, volume=None):
    play({"uris": list(uris)[:100], "offset": {"position": int(index)}}, device_id, volume)


def control(action, device_id, **query):
    """Remote device control: pause, play, next, previous, seek, shuffle, repeat, volume."""
    method, path = {
        "pause": ("PUT", "me/player/pause"), "play": ("PUT", "me/player/play"),
        "next": ("POST", "me/player/next"), "previous": ("POST", "me/player/previous"),
        "seek": ("PUT", "me/player/seek"), "shuffle": ("PUT", "me/player/shuffle"),
        "repeat": ("PUT", "me/player/repeat"), "volume": ("PUT", "me/player/volume"),
    }[action]
    check(*player_api(method, path, device_id=device_id, **query), f"Spotify {action}")


def set_shuffle(state, device_id):
    control("shuffle", device_id, state="true" if state else "false")


def queue_add(uri, device_id):
    check(*player_api("POST", "me/player/queue", uri=uri, device_id=device_id),
           "Spotify queue")


def queue(limit=50):
    """Current track + what plays next."""
    data = check(*player_api("GET", "me/player/queue"), "Spotify queue")
    items = ([data["currently_playing"]] if data.get("currently_playing") else []) \
        + (data.get("queue") or [])
    tracks = [{**format_track(t, i + 1), "is_current": i == 0}
              for i, t in enumerate(items[:limit]) if t]
    return {"tracks": tracks, "total": len(tracks), "reorder": False}


def jump_to(uri, following, device_id, volume=None):
    """Play a queue entry directly (the API has no "skip to N").

    Inside the current context: restart the context at that track, so the rest
    of the playlist still follows. Otherwise play it plus what was queued after it.
    """
    state = remote_state() or {}
    ctx = state.get("context")
    if ctx and not ctx.startswith("spotify:artist:"):
        try:
            play({"context_uri": ctx, "offset": {"uri": uri}}, device_id, volume)
            return
        except SpotifyError:
            pass
    play({"uris": [uri, *following][:100]}, device_id, volume)
