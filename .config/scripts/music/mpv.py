"""mpv for YouTube audio: process, JSON IPC commands, change observer.

mpv's playlist is the YouTube queue. Two connections to its IPC socket:
commands share one that stays open (a status needs several property reads);
an observer watches the properties the panel shows and calls on_change() on
every change, so the daemon pushes status instead of polling. A daemon
restart (QuickShell reload or restart) re-adopts an mpv that is still playing.
"""

import json
import os
import socket
import subprocess
import threading
import time

# Out of the quickshell unit's cgroup: playback survives a shell restart.
# systemd-run --scope becomes the program itself, so pid and exit are its own.
OWN_SCOPE = ["systemd-run", "--user", "--scope", "--quiet", "--collect", "--"]
SOCKET = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "music-mpv.sock")
OBSERVED = ["pause", "duration", "path", "playlist-pos", "playlist-count",
            "loop-playlist", "volume"]


def _connect(timeout=1.0):
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.settimeout(timeout)
    s.connect(SOCKET)
    return s


def video_id(text):
    """11-char video id from a yt:video:ID uri or any YouTube URL."""
    from .youtube import URL_RE
    if not text:
        return ""
    if text.startswith("yt:video:"):
        return text[len("yt:video:"):]
    m = URL_RE.search(text)
    return m.group(1) if m else ""


class _Stale(OSError):
    """The shared connection turned out dead before any reply arrived."""


def _url(vid):
    return f"https://www.youtube.com/watch?v={vid}"


class Mpv:
    def __init__(self, on_change):
        self._on_change = on_change
        self._proc = None
        self._io = threading.Lock()  # one command at a time on the shared connection
        self._conn = None
        self._buf = b""
        self._req = 0
        self._gen = 0                # observer generation (one per mpv process)
        self.pending = ""            # video id that was started but is not playing yet
        if self.command("get_property", "pid") is not None:
            self._observe()          # adopt an mpv left playing by a previous daemon

    # ── IPC ──────────────────────────────────────────────────────────────

    def command(self, *args):
        """Run one command; returns its data (True when there is none), None on error."""
        with self._io:
            reused = self._conn is not None
            try:
                return self._roundtrip(args)
            except _Stale:
                # mpv was restarted since the connection was opened: once more
                # on a new one. Nothing was received, so nothing ran twice.
                self._drop()
                if not reused:
                    return None
            except OSError:
                self._drop()
                return None
            try:
                return self._roundtrip(args)
            except OSError:
                self._drop()
                return None

    def _roundtrip(self, args):
        if self._conn is None:
            self._conn = _connect()
            self._buf = b""
            # Events go to the observer connection; here they would pile up unread.
            self._conn.sendall(b'{"command": ["disable_event", "all"], "request_id": 0}\n')
        self._req += 1
        rid = self._req
        try:
            self._conn.sendall((json.dumps({"command": list(args), "request_id": rid}) + "\n").encode())
        except socket.timeout:
            raise
        except OSError:
            raise _Stale()
        got = False
        while True:
            while b"\n" in self._buf:
                line, self._buf = self._buf.split(b"\n", 1)
                try:
                    msg = json.loads(line)
                except ValueError:
                    continue
                if msg.get("request_id") != rid:
                    continue            # an earlier reply or an event, not ours
                if msg.get("error") != "success":
                    return None
                return msg.get("data", True)
            chunk = self._conn.recv(65536)
            if not chunk:
                raise OSError("mpv closed the connection") if got else _Stale()
            got = True
            self._buf += chunk

    def _drop(self):
        if self._conn is not None:
            try:
                self._conn.close()
            except OSError:
                pass
        self._conn = None

    def get(self, prop):
        return self.command("get_property", prop)

    def set(self, prop, value):
        return self.command("set_property", prop, value)

    # ── state ────────────────────────────────────────────────────────────

    def active(self):
        if self._proc is not None and self._proc.poll() is None:
            return True
        return os.path.exists(SOCKET) and self.get("pid") is not None

    def playlist(self):
        return self.get("playlist") or []

    # ── control ──────────────────────────────────────────────────────────

    def play(self, vid):
        self.kill()
        try:
            os.remove(SOCKET)
        except FileNotFoundError:
            pass
        self.pending = vid
        self._gen += 1
        self._proc = subprocess.Popen(
            [*OWN_SCOPE, "mpv", "--no-video", "--really-quiet", "--no-terminal", "--idle=no",
             # bestaudio: otherwise yt-dlp also resolves the top video format (4K)
             "--ytdl-format=bestaudio/best",
             # visionos client: YouTube attaches no pre-roll ad to it, so yt-dlp
             # reports no "available at" delay and mpv skips its 5 s wait.
             "--ytdl-raw-options-append=extractor-args=youtube:player_client=visionos",
             # Full level into the Music output; its onward stream is the music
             # volume. "qs-music": EasyEffects leaves it alone (preset blocklist),
             # so it stays there; the onward stream then goes through EasyEffects.
             "--audio-client-name=qs-music", "--audio-device=pipewire/music", "--volume=100",
             f"--input-ipc-server={SOCKET}", _url(vid)],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            stdin=subprocess.DEVNULL, start_new_session=True,
        )
        for _ in range(40):
            if os.path.exists(SOCKET):
                break
            time.sleep(0.025)
        self._observe()
        return True

    def append(self, vid):
        if not self.active():
            return self.play(vid)
        return self.command("loadfile", _url(vid), "append-play") is not None

    def move(self, frm, to):
        """Move entry frm to final index to (0-based)."""
        if frm == to:
            return True
        # mpv's playlist-move takes the index of the entry to insert *before*
        target = to + 1 if to > frm else to
        return self.command("playlist-move", frm, target) is not None

    def kill(self):
        self.pending = ""
        if self.command("quit") is None and self._proc is not None:
            self._proc.kill()
        if self._proc is not None:
            try:
                self._proc.wait(timeout=2)
            except subprocess.TimeoutExpired:
                self._proc.kill()
        self._proc = None
        with self._io:
            self._drop()

    # ── observer ─────────────────────────────────────────────────────────

    def _observe(self):
        threading.Thread(target=self._observe_loop, args=(self._gen,), daemon=True).start()

    def _observe_loop(self, gen):
        s = None
        for _ in range(100):                 # mpv creates the socket shortly after start
            try:
                s = _connect(timeout=None)
                break
            except OSError:
                if self._proc is not None and self._proc.poll() is not None:
                    break
                time.sleep(0.05)
        if s is None:
            if gen == self._gen:
                self.pending = ""
            self._on_change()
            return
        try:
            for i, prop in enumerate(OBSERVED, 1):
                s.sendall((json.dumps({"command": ["observe_property", i, prop]}) + "\n").encode())
            buf = b""
            while True:
                chunk = s.recv(65536)
                if not chunk:
                    break
                buf += chunk
                changed = False
                while b"\n" in buf:
                    line, buf = buf.split(b"\n", 1)
                    try:
                        msg = json.loads(line)
                    except ValueError:
                        continue
                    ev = msg.get("event")
                    if (ev == "property-change" and msg.get("name") == "duration"
                            and msg.get("data") and gen == self._gen):
                        self.pending = ""
                    if ev in ("property-change", "playback-restart", "seek", "end-file", "file-loaded"):
                        changed = True
                if changed:
                    self._on_change()
        except OSError:
            pass
        finally:
            s.close()
        if gen == self._gen:
            self.pending = ""
        self._on_change()                    # mpv exited: end of the YouTube queue
