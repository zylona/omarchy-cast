"""Short-session token gate for websockify's RFB WebSocket endpoint."""

import fcntl
import hashlib
import hmac
import json
import os
import time
from pathlib import Path
from websockify.token_plugins import BasePlugin


class SessionToken(BasePlugin):
    def lookup(self, token, client_ip="unknown"):
        try:
            with open(self.source, encoding="utf-8") as token_file:
                value = json.load(token_file)
        except (OSError, ValueError):
            return None

        mode = value.get("mode", "random") if isinstance(value, dict) else "random"
        expected = value.get("secret", "") if isinstance(value, dict) else str(value)
        if mode == "none":
            if token != "no-password":
                return None
        else:
            _, blocked_until = self._attempt_state(client_ip)
            if blocked_until > time.time():
                return None
            if not isinstance(expected, str) or not isinstance(token, str):
                self._record_failure(client_ip)
                return None
            try:
                matches = hmac.compare_digest(token.encode("utf-8"), expected.encode("utf-8"))
            except UnicodeEncodeError:
                matches = False
            if not matches:
                self._record_failure(client_ip)
                return None
            self._clear_failures(client_ip)

        try:
            limit = max(1, min(8, int(value.get("max_viewers", 1))))
            reject_port = int(value.get("full_reject_port", 0))
            wayvnc_port = int(value.get("wayvnc_port", 5900))
            wayvnc_pid = int(value.get("wayvnc_pid", 0))
        except (AttributeError, TypeError, ValueError):
            limit, reject_port = 1, 0
            wayvnc_port = 5900
            wayvnc_pid = 0

        # Refuse new viewer sockets as soon as the session's WayVNC process
        # exits, even during the supervisor's short cleanup interval.
        try:
            os.kill(wayvnc_pid, 0)
            if Path(f"/proc/{wayvnc_pid}/stat").read_text().split()[2] == "Z":
                return None
        except (OSError, ValueError, IndexError):
            return None

        # Websockify forks a worker per connection. Each worker atomically
        # acquires a slot; the kernel releases it when the worker exits.
        for slot in range(limit):
            lock_path = f"{self.source}.viewer-lock-{slot}"
            fd = os.open(lock_path, os.O_CREAT | os.O_RDWR, 0o600)
            try:
                fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError:
                os.close(fd)
                continue
            self._viewer_fd = fd
            if not 1 <= wayvnc_port <= 65535:
                os.close(fd)
                return None
            return ("127.0.0.1", str(wayvnc_port))

        if 1 <= reject_port <= 65535:
            return ("127.0.0.1", str(reject_port))
        return None

    def _client_key(self, client_ip):
        return hashlib.sha256(str(client_ip).encode("utf-8", "replace")).hexdigest()

    def _update_attempts(self, update):
        path = self.source + ".attempts"
        fd = os.open(path, os.O_CREAT | os.O_RDWR, 0o600)
        try:
            fcntl.flock(fd, fcntl.LOCK_EX)
            try:
                data = os.read(fd, 65536)
                entries = json.loads(data.decode("utf-8") or "{}")
                if not isinstance(entries, dict):
                    entries = {}
            except (UnicodeError, ValueError):
                entries = {}
            now = time.time()
            entries = {key: value for key, value in entries.items()
                       if isinstance(value, dict) and float(value.get("seen", 0)) > now - 600}
            result = update(entries, self._client_key(getattr(self, "_client_ip", "unknown")), now)
            if len(entries) > 256:
                entries = dict(sorted(entries.items(), key=lambda item: float(item[1].get("seen", 0)))[-256:])
            encoded = json.dumps(entries, separators=(",", ":")).encode("utf-8")
            os.lseek(fd, 0, os.SEEK_SET)
            os.ftruncate(fd, 0)
            os.write(fd, encoded)
            return result
        finally:
            os.close(fd)

    def _attempt_state(self, client_ip):
        self._client_ip = client_ip
        def read(entries, key, now):
            item = entries.get(key, {})
            return int(item.get("count", 0)), float(item.get("blocked_until", 0))
        return self._update_attempts(read)

    def _record_failure(self, client_ip):
        self._client_ip = client_ip
        def record(entries, key, now):
            item = entries.get(key, {})
            count = int(item.get("count", 0)) + 1
            entries[key] = {"count": count, "blocked_until": now + 60 if count >= 5 else 0, "seen": now}
        self._update_attempts(record)

    def _clear_failures(self, client_ip):
        self._client_ip = client_ip
        def clear(entries, key, _now):
            entries.pop(key, None)
        self._update_attempts(clear)


def main():
    raise SystemExit("This module is loaded by websockify, not run directly")


if __name__ == "__main__":
    main()
