"""The official Spotify client on this computer, over MPRIS (playerctl):
status, pause, skip, seek, shuffle, repeat. Local, instant, no API quota.
"""

import subprocess

PLAYER = "spotify"                      # MPRIS name of the official client


def _playerctl(*args, timeout=2):
    try:
        r = subprocess.run(["playerctl", "-p", PLAYER, *args],
                           capture_output=True, text=True, timeout=timeout)
        return r.stdout.strip() if r.returncode == 0 else ""
    except (OSError, subprocess.SubprocessError):
        return ""


_FIELDS = ["status", "artist", "title", "album", "mpris:artUrl",
           "mpris:length", "position", "mpris:trackid", "shuffle", "loop"]


def status():
    """Local client status in the daemon's format, or None if nothing is loaded."""
    # Trailing "." keeps empty last fields from being stripped with the newline.
    out = _playerctl("metadata", "--format",
                     "\t".join("{{%s}}" % f for f in _FIELDS) + "\t.")
    parts = out.split("\t")
    if len(parts) < len(_FIELDS) + 1 or parts[0].lower() not in ("playing", "paused"):
        return None
    v = dict(zip(_FIELDS, parts))

    def usec(x):
        try:
            return int(x) / 1_000_000
        except ValueError:
            return 0

    track_id = v["mpris:trackid"].rsplit("/", 1)[-1].rsplit(":", 1)[-1]
    return {
        "state": v["status"].lower(),
        "title": v["title"], "artist": v["artist"], "album": v["album"],
        "art_url": v["mpris:artUrl"],
        "uri": f"spotify:track:{track_id}" if track_id else "",
        "position": usec(v["position"]), "duration": usec(v["mpris:length"]),
        "shuffle": v["shuffle"].lower() in ("true", "on"),
        "repeat": v["loop"].lower() in ("playlist", "track"),
        "single": v["loop"].lower() == "track",
        "source": "spotify",
    }


def follow_command():
    """playerctl command that prints a line on every local client change."""
    return ["playerctl", "-p", PLAYER, "-F", "metadata", "--format",
            "{{status}} {{mpris:trackid}} {{shuffle}} {{loop}}"]


def toggle():
    _playerctl("play-pause")


def pause():
    _playerctl("pause")


def next():
    _playerctl("next")


def prev():
    _playerctl("previous")


def seek(seconds):
    _playerctl("position", str(int(seconds)))


def shuffle():
    _playerctl("shuffle", "Toggle")


def repeat():
    current = _playerctl("loop").lower()
    _playerctl("loop", "None" if current in ("playlist", "track") else "Playlist")
