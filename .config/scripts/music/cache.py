"""Small in-memory caches for a process that runs for the whole session."""

import threading
import time


class Capped(dict):
    """A dict that keeps the `size` most recently set keys."""

    def __init__(self, size):
        super().__init__()
        self._size = size

    def __setitem__(self, key, value):
        self.pop(key, None)                 # re-setting a key makes it the newest
        super().__setitem__(key, value)
        while len(self) > self._size:
            del self[next(iter(self))]

    def setdefault(self, key, default=None):
        if key not in self:
            self[key] = default
        return self[key]


class Expiring:
    """key -> value, each kept for `ttl` seconds. Expired entries are dropped
    on every write, so the cache holds only what was used lately."""

    def __init__(self, ttl):
        self._ttl = ttl
        self._lock = threading.Lock()
        self._items = {}                    # key -> (stored at, value)

    def get(self, key):
        with self._lock:
            hit = self._items.get(key)
            return hit[1] if hit and time.time() - hit[0] < self._ttl else None

    def put(self, key, value):
        now = time.time()
        with self._lock:
            self._items = {k: v for k, v in self._items.items() if now - v[0] < self._ttl}
            self._items[key] = (now, value)

    def drop(self, key):
        with self._lock:
            self._items.pop(key, None)

    def cached(self, key, build):
        """The cached value, or build() stored and returned."""
        value = self.get(key)
        if value is None:
            value = build()
            self.put(key, value)
        return value
