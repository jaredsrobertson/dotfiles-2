"""Spotify Web API access: secrets, the two tokens, authorized requests.

Two tokens, because Spotify's Feb 2026 Development Mode rules stop new
personal apps from reading playlists they don't own (403) and cap search at 10:

    reader  Mopidy's app (auth.mopidy.com, client credentials from
            mopidy.com/ext/spotify). Library reads: playlists, playlist
            tracks, Liked Songs, search. Mopidy itself is not installed.
    player  Own developer app (PKCE, client ID only; spotify-connect.py login).
            Playback, queue, devices / Spotify Connect, volume, likes.

Secrets: ~/.local/state/spotify-connect/auth.json (mode 600, never in dotfiles).
"""

import base64
import json
import os
import threading
import time
import urllib.parse

from .. import net

AUTH_FILE = os.path.expanduser("~/.local/state/spotify-connect/auth.json")
ACCOUNTS = "https://accounts.spotify.com"
READER_TOKEN_URL = "https://auth.mopidy.com/spotify/token"
API = "https://api.spotify.com/v1"


class SpotifyError(Exception):
    pass


# ── secrets ───────────────────────────────────────────────────────────────

_auth_lock = threading.Lock()


def load_auth():
    try:
        with open(AUTH_FILE) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def save_auth(auth):
    os.makedirs(os.path.dirname(AUTH_FILE), mode=0o700, exist_ok=True)
    fd = os.open(AUTH_FILE + ".tmp", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        json.dump(auth, f)
    os.replace(AUTH_FILE + ".tmp", AUTH_FILE)


def update_auth(**fields):
    with _auth_lock:
        auth = load_auth()
        auth.update(fields)
        save_auth(auth)


def store_player_tokens(tok, client_id=None):
    fields = {
        "access_token": tok["access_token"],
        "expires_at": time.time() + int(tok.get("expires_in", 3600)),
    }
    if tok.get("refresh_token"):
        fields["refresh_token"] = tok["refresh_token"]
    if client_id:
        fields["client_id"] = client_id
    update_auth(**fields)


def reader_credentials():
    """(client_id, client_secret) of Mopidy's app, or (None, None)."""
    r = load_auth().get("reader") or {}
    if r.get("client_id") and r.get("client_secret"):
        return r["client_id"], r["client_secret"]
    return None, None


def player_linked():
    return bool(load_auth().get("refresh_token"))



# ── tokens ────────────────────────────────────────────────────────────────

class _Token:
    def __init__(self, fetch):
        self._fetch = fetch
        self._lock = threading.Lock()
        self._value = None
        self._expires = 0

    def get(self):
        with self._lock:
            if not self._value or time.time() > self._expires - 60:
                self._value, self._expires = self._fetch()
            return self._value

    def invalidate(self):
        with self._lock:
            self._value = None


def _fetch_player():
    auth = load_auth()
    if not auth.get("refresh_token"):
        raise SpotifyError("Spotify not linked: run spotify-connect.py login")
    if auth.get("access_token") and time.time() < auth.get("expires_at", 0) - 60:
        return auth["access_token"], auth["expires_at"]
    status, tok = net.request("POST", f"{ACCOUNTS}/api/token", form={
        "grant_type": "refresh_token",
        "refresh_token": auth["refresh_token"],
        "client_id": auth["client_id"],
    })
    if status != 200 or "access_token" not in tok:
        raise SpotifyError("Spotify login expired: run spotify-connect.py login")
    store_player_tokens(tok)
    return tok["access_token"], time.time() + int(tok.get("expires_in", 3600))


def _fetch_reader():
    cid, secret = reader_credentials()
    if not cid:
        raise SpotifyError("No Mopidy Spotify credentials: run spotify-connect.py reader")
    basic = base64.b64encode(f"{cid}:{secret}".encode()).decode()
    status, tok = net.request("POST", READER_TOKEN_URL,
                              headers={"Authorization": f"Basic {basic}"},
                              form={"grant_type": "client_credentials"})
    if status != 200 or "access_token" not in tok:
        raise SpotifyError("Mopidy Spotify credentials rejected: re-authenticate at "
                           "mopidy.com/ext/spotify, then spotify-connect.py reader")
    return tok["access_token"], time.time() + int(tok.get("expires_in", 3600))


_player_token = _Token(_fetch_player)
reader_token = _Token(_fetch_reader)


def _call(token, method, path, body=None, **query):
    url = path if path.startswith("https://") else f"{API}/{path}"
    query = {k: v for k, v in query.items() if v is not None}
    if query:
        url += ("&" if "?" in url else "?") + urllib.parse.urlencode(query)
    for attempt in (0, 1):
        status, data = net.request(method, url, body=body,
                                   headers={"Authorization": f"Bearer {token.get()}"})
        if status == 401 and attempt == 0:
            token.invalidate()
            continue
        return status, data


def player_api(method, path, body=None, **query):
    return _call(_player_token, method, path, body, **query)


def reader_api(method, path, body=None, **query):
    return _call(reader_token, method, path, body, **query)


def error_text(status, data):
    err = data.get("error") if isinstance(data, dict) else None
    msg = err.get("message") if isinstance(err, dict) else err
    if status == 0:
        return f"network error ({msg})" if msg else "network error"
    return f"HTTP {status} {msg}" if msg else f"HTTP {status}"


def check(status, data, what):
    if not 200 <= status < 300:
        raise SpotifyError(f"{what}: {error_text(status, data)}")
    return data


def user_id():
    uid = load_auth().get("user_id")
    if uid:
        return uid
    me = check(*reader_api("GET", "me"), "Spotify profile")
    update_auth(user_id=me["id"])
    return me["id"]
