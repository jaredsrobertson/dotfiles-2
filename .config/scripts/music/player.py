"""The panel's player: one front for whatever is playing, pushes status.

What plays, in order of precedence (backends.py):
    mpv           YouTube (its playlist is the YouTube queue)
    Spotify Connect device elsewhere (phone, speaker): Web API, polled
    Spotify client on this computer: MPRIS, change-driven via playerctl -F

Status is recomputed only when something changes (mpv observer, playerctl
follow, a command) or, for a remote device, on a slow poll; it is pushed to
QuickShell as an event. Each new track that plays is logged to history.
Reading the status changes nothing; the status loop is what reacts to it
(history, audio routing).
"""

import json
import os
import random
import subprocess
import sys
import threading
import time

from . import backends, history, lyrics, mpv as mpvmod, volume, youtube
from .cache import Capped
from .spotify import auth, connect, library, mpris
from .spotify.auth import SpotifyError

REMOTE_POLL_PLAYING = 3        # seconds
REMOTE_POLL_PAUSED = 15
TRANSFER_GRACE = 8             # seconds Spotify's API may still report the old device
PREFS_FILE = os.path.expanduser("~/.local/state/music/prefs.json")
LOADING_TIMEOUT = 20
TRACK_CACHE = 500              # tracks whose like state / links are remembered


def _notify(message):
    """Playback errors: the panel may be closed (media keys), so tell the desktop."""
    try:
        subprocess.Popen(["notify-send", "-a", "Music", "Music", message],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except OSError:
        pass


def _log(*args):
    print("music-daemon:", *args, file=sys.stderr, flush=True)


def _stopped():
    return {"state": "stopped", "title": "", "artist": "", "album": "", "art_url": "",
            "uri": "", "position": 0, "duration": 0, "shuffle": False,
            "repeat": False, "single": False, "source": ""}


def _spotify_track(st):
    """The status' track URI if it is a Spotify track, else ""."""
    uri = st.get("uri") or ""
    return uri if st.get("source") == "spotify" and uri.startswith("spotify:track:") else ""


class Player:
    def __init__(self, emit):
        self._emit = emit
        self.history = history.History()
        self.volume = volume.load()
        self.remote = None              # Connect device playing elsewhere: {"id", "name", ...}
        self._loading = None            # {"prev": uri, "until": t} after a play request
        self._spotify_queue = []        # uris of the last Spotify queue sent to the panel
        self._liked = Capped(TRACK_CACHE)   # track uri -> bool (None while asking)
        self._links = Capped(TRACK_CACHE)   # track uri -> {"artists": [...], "album": {...}}
        self._transfer_until = 0        # after a device switch: trust it, poll fast
        self._last = {}
        self._dirty = threading.Event()
        self.mpv = mpvmod.Mpv(self.touch)
        self._yt = backends.Mpv(self.mpv, self._yt_fallback)
        self._local = backends.Mpris()
        self._router = volume.Router(self.touch)
        for target in (self._status_loop, self._follow_spotify, self._discover_remote):
            threading.Thread(target=target, daemon=True).start()
        self.touch()

    def touch(self):
        self._dirty.set()

    def _backend(self):
        if self.mpv.active():
            return self._yt
        if self.remote:
            return backends.Connect(self.remote, self._last)
        return self._local

    # ── status ───────────────────────────────────────────────────────────

    def _follow_spotify(self):
        while True:
            try:
                p = subprocess.Popen(mpris.follow_command(), stdout=subprocess.PIPE,
                                     stderr=subprocess.DEVNULL, text=True)
                for _ in p.stdout:
                    self.touch()
                p.wait()
            except OSError:
                pass
            time.sleep(3)

    def _discover_remote(self):
        """Is Spotify's active session on another device (phone, speaker)?

        Run at start and whenever the panel asks for status (it opens), so a
        switch made in the Spotify app or on the phone is picked up.
        """
        if not auth.player_linked() or self.mpv.active():
            return
        try:
            st = connect.remote_state()
        except SpotifyError:
            return
        if st and st["device"]["id"] and not st["device"]["local"]:
            self.remote = st["device"]
        elif st and st["device"]["local"]:
            self.remote = None
        self.touch()

    def refresh(self):
        self._discover_remote()
        return self.status()

    def _status_loop(self):
        while True:
            timeout = None
            if self.remote:
                timeout = REMOTE_POLL_PLAYING if self._last.get("state") == "playing" \
                    else REMOTE_POLL_PAUSED
            if self._loading or time.time() < self._transfer_until:
                timeout = 1
            self._dirty.wait(timeout)
            time.sleep(0.04)            # coalesce bursts (mpv sends several changes at once)
            self._dirty.clear()
            try:
                st = self.status()
                self._router.update(st, st["source"] == "spotify" and not self.remote, self.volume)
            except Exception as e:      # never let the loop die
                _log("status failed:", repr(e))
                continue
            self._last = st
            self._emit("status", st)
            self._log_history(st)

    def _yt_fallback(self, vid):
        h = self.history.find(f"yt:video:{vid}")
        return {"name": h["name"], "artist": h.get("artist", "")} if h else None

    def _spotify_status(self):
        local = mpris.status()
        if self.remote:
            # The desktop client mirrors remote playback over MPRIS ("Playing"
            # while the phone plays), so in remote mode the API decides.
            try:
                rs = connect.remote_state()
            except SpotifyError:
                return local or _stopped()
            if time.time() < self._transfer_until and (not rs or rs["device"]["id"] != self.remote["id"]):
                # Just switched: the API still reports the old device. Show the
                # one picked (with whatever track info there is) until it agrees.
                st = dict(rs or local or _stopped())
                st["source"] = "spotify"
                st["device"] = dict(self.remote)
                return st
            if rs and rs["device"]["id"] and not rs["device"]["local"]:
                self._transfer_until = 0
                self.remote = rs["device"]      # follows device switches made elsewhere
                return rs
            self.remote = None                  # back on this computer, or no session
        return local or _stopped()

    def status(self):
        st = self._yt.status() if self.mpv.active() else self._spotify_status()
        if self._loading:
            done = (st["state"] == "playing" and not st.get("loading")
                    and st["uri"] != self._loading["prev"])
            if done or time.time() > self._loading["until"]:
                self._loading = None
        st["loading"] = bool(st.get("loading") or self._loading)
        st.setdefault("can_reorder", False)
        st["liked"] = self._track_info(st, self._liked, library.liked)
        st["links"] = st.pop("links", None) or self._track_info(st, self._links, library.track_links)
        st["music_sink"] = volume.music_sink() is not None
        st.pop("context", None)
        dev = st.pop("device", None)
        if self.remote and st["source"] == "spotify" and dev:
            st["device"] = {"name": dev["name"], "type": dev["type"], "remote": True}
            st["volume"] = dev.get("volume") if dev.get("volume") is not None else self.volume
        else:
            st["device"] = {"name": "This computer", "type": "Computer", "remote": False}
            st["volume"] = self.volume
        return st

    def _track_info(self, st, cache, fetch):
        """What `cache` knows about the status' Spotify track: the like state
        (True / False) or its artist + album links. None for anything else and
        until fetch(uri), asked once per track in the background, has answered."""
        uri = _spotify_track(st)
        if not uri:
            return None
        if uri not in cache:
            cache[uri] = None
            threading.Thread(target=self._ask, args=(uri, cache, fetch), daemon=True).start()
        return cache[uri]

    def _ask(self, uri, cache, fetch):
        try:
            cache[uri] = fetch(uri)
        except SpotifyError:
            return                      # stays None: shown as unknown
        self.touch()

    def _log_history(self, st):
        if st["state"] != "playing" or st["loading"] or not st["uri"] or not st["title"]:
            return
        if st["uri"] == (self.history.items(limit=1) or [{}])[0].get("uri"):
            return
        image = st["art_url"]
        if st["source"] == "yt":
            image = youtube.thumb(mpvmod.video_id(st["uri"]), "default")
        self.history.add({"name": st["title"], "artist": st["artist"], "album": st["album"],
                          "uri": st["uri"], "image": image, "source": st["source"]})
        self._emit("recent", None)

    # ── helpers ──────────────────────────────────────────────────────────

    def _target(self):
        """Spotify device to play on: the remote one in use, else this computer."""
        return self.remote["id"] if self.remote else connect.local_device_id()

    def _pin(self):
        """Spotify client volume to set at play start (this computer only):
        100 into the Music output, else the music volume itself."""
        if self.remote:
            return None
        return 100 if volume.music_sink() is not None else self.volume

    def _current_uri(self):
        """What is playing right now (not the last pushed status, which can lag)."""
        if self.mpv.active():
            return self._yt.current_uri()
        local = mpris.status()
        if local and not self.remote:
            return local["uri"]
        return self._last.get("uri", "")

    def _start_loading(self):
        self._loading = {"prev": self._current_uri(), "until": time.time() + LOADING_TIMEOUT}
        self.touch()

    def _guard(self, fn):
        try:
            return fn()
        except SpotifyError as e:
            self._loading = None
            self.touch()
            _notify(str(e))
            raise

    def _pause_spotify(self):
        local = mpris.status()
        if local and local["state"] == "playing":
            mpris.pause()
        elif self.remote and self._last.get("state") == "playing":
            try:
                connect.control("pause", self.remote["id"])
            except SpotifyError:
                pass

    # ── commands: start playback ─────────────────────────────────────────

    def play(self, uri):
        if uri.startswith("yt:"):
            vid = mpvmod.video_id(uri)
            if not vid:
                raise ValueError(f"not a YouTube uri: {uri}")
            self._pause_spotify()
            self._start_loading()
            self.mpv.play(vid, self.volume, volume.music_sink() is not None)
        else:
            self.mpv.kill()
            self._start_loading()
            self._guard(lambda: connect.play({"uris": [uri]}, self._target(), self._pin()))
        self.touch()

    def play_context(self, context, track_uri=None, index=0, shuffle=False, total=0):
        self.mpv.kill()
        self._start_loading()

        def go():
            dev = self._target()
            if shuffle:
                start = random.randrange(total) if total > 0 else 0
                connect.play_context(context, dev, None, start, self._pin())
            else:
                connect.play_context(context, dev, track_uri, index, self._pin())
            if shuffle or track_uri is None:      # Shuffle / Play buttons set the mode
                try:
                    connect.set_shuffle(shuffle, dev)
                except SpotifyError:
                    pass
        self._guard(go)
        self.touch()

    def play_uris(self, uris, index=0):
        """A list of tracks from one of them (artist top songs)."""
        self.mpv.kill()
        self._start_loading()
        self._guard(lambda: connect.play_uris(uris, index, self._target(), self._pin()))
        self.touch()

    # ── commands: transport (the active backend) ─────────────────────────

    def toggle(self):
        if self._guard(self._backend().toggle) is False:
            last = self.history.items(limit=1)      # nothing loaded: resume the last track
            if last:
                self.play(last[0]["uri"])
        self.touch()

    def next(self):
        self._guard(self._backend().next)
        self.touch()

    def prev(self):
        self._guard(self._backend().prev)
        self.touch()

    def seek(self, seconds):
        seconds = max(0, float(seconds))
        self._guard(lambda: self._backend().seek(seconds))
        self.touch()

    def shuffle(self):
        self._guard(self._backend().shuffle)
        self.touch()

    def repeat(self):
        self._guard(self._backend().repeat)
        self.touch()

    def set_volume(self, v):
        v = max(0, min(100, int(v)))
        backend = self._backend()
        if not self._guard(lambda: backend.set_volume(v)):
            # Players on this computer share one stored level.
            self.volume = v
            volume.save(v)
            if volume.music_sink() is not None and volume.set_music_output(v):
                pass                          # players stay at 100 inside the Music output
            else:
                if backend is self._yt:
                    self.mpv.set("volume", v)
                volume.set_spotify_stream(v)  # keep the local client level in step
        self.touch()

    # ── commands: queue ──────────────────────────────────────────────────

    def queue(self, limit=50):
        backend = self._backend()
        q = backend.queue(limit)
        if q is None:
            return {"tracks": [], "total": 0, "reorder": False}
        if backend is not self._yt:
            self._spotify_queue = [t["uri"] for t in q["tracks"]]
        return q

    def queue_add(self, uri):
        if uri.startswith("yt:"):
            vid = mpvmod.video_id(uri)
            if not self.mpv.active():
                self._pause_spotify()
                self._start_loading()
            self.mpv.append(vid, self.volume, volume.music_sink() is not None)
        else:
            self._guard(lambda: connect.queue_add(uri, self._target()))
        self.touch()

    def queue_play(self, position, uri=""):
        """Jump to queue entry `position` (1-based)."""
        if self.mpv.active():
            self.mpv.set("playlist-pos", int(position) - 1)
        else:
            following = []
            if uri in self._spotify_queue:
                following = self._spotify_queue[self._spotify_queue.index(uri) + 1:]
            self._start_loading()
            self._guard(lambda: connect.jump_to(uri, following, self._target(), self._pin()))
        self.touch()

    def queue_move(self, frm, to):
        """Reorder the YouTube queue (1-based final positions). Spotify has no API for it."""
        if not self.mpv.active():
            raise ValueError("only the YouTube queue can be reordered")
        if not self.mpv.move(int(frm) - 1, int(to) - 1):
            raise ValueError("mpv refused the move")
        self.touch()

    # ── commands: library ────────────────────────────────────────────────

    def like(self, uri="", on=None):
        """Like / unlike a track (default: the current one, toggled)."""
        uri = uri or self._last.get("uri", "")
        if not uri.startswith("spotify:track:"):
            raise ValueError("only Spotify tracks can be liked")
        if on is None:
            on = not self._liked.get(uri)
        self._guard(lambda: library.set_liked(uri, bool(on)))
        self._liked[uri] = bool(on)
        self.touch()
        self._emit("library", None)
        return bool(on)

    # ── commands: Spotify Connect ────────────────────────────────────────

    def devices(self):
        devs = connect.devices()
        # Spotify's own "active" flag is the truth; nothing active = this computer.
        any_active = any(d["active"] for d in devs)
        for d in devs:
            d["current"] = d["active"] if any_active else d["local"]
        return devs

    def transfer(self, device_id):
        devs = {d["id"]: d for d in connect.devices()}
        dev = devs.get(device_id)
        if device_id == "local" or (dev and dev["local"]):
            local = self._guard(connect.local_device_id)
            self._guard(lambda: connect.transfer(local))
            self.remote = None
            self._transfer_until = 0
            try:
                auth.player_api("PUT", "me/player/volume",
                                volume_percent=self.volume, device_id=local)
            except SpotifyError:
                pass
        else:
            if not dev:
                raise ValueError("device is gone")
            self.mpv.kill()                   # the music moves off this computer
            self._guard(lambda: connect.transfer(device_id))
            self.remote = {"id": device_id, "name": dev["name"], "type": dev["type"],
                           "local": False, "volume": dev.get("volume")}
            self._transfer_until = time.time() + TRANSFER_GRACE
        self.touch()

    # ── commands: browse ─────────────────────────────────────────────────

    def prefs(self):
        try:
            with open(PREFS_FILE) as f:
                return json.load(f)
        except (OSError, ValueError):
            return {}

    def set_pref(self, key, value):
        p = self.prefs()
        p[key] = value
        os.makedirs(os.path.dirname(PREFS_FILE), exist_ok=True)
        with open(PREFS_FILE + ".tmp", "w") as f:
            json.dump(p, f)
        os.replace(PREFS_FILE + ".tmp", PREFS_FILE)
        return p

    def recent(self, source=None, limit=200):
        return self.history.items(source or None, int(limit))

    def lyrics(self, title, artist, album="", duration=0, source="spotify"):
        return lyrics.get(title, artist, album, float(duration or 0), source)
