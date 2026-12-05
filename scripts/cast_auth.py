"""Short-session token gate for websockify's RFB WebSocket endpoint."""

import fcntl
import hmac
import json
import os
from websockify.token_plugins import BasePlugin


class SessionToken(BasePlugin):
    def lookup(self, token):
        try:
            with open(self.source, encoding="utf-8") as token_file:
                value = json.load(token_file)
        except (OSError, ValueError):
            return None

        mode = value.get("mode", "random") if isinstance(value, dict) else "random"
        expected = value.get("secret", "") if isinstance(value, dict) else str(value)
        if mode == "none":
            if token != "no-password":
                self._record_failure()
                return None
        else:
            if self._attempt_count() >= 5:
                return None
            if not isinstance(expected, str) or not isinstance(token, str):
                self._record_failure()
                return None
            try:
                matches = hmac.compare_digest(token.encode("utf-8"), expected.encode("utf-8"))
            except UnicodeEncodeError:
                matches = False
            if not matches:
                self._record_failure()
                return None

        try:
            limit = max(1, min(8, int(value.get("max_viewers", 1))))
            reject_port = int(value.get("full_reject_port", 0))
        except (AttributeError, TypeError, ValueError):
            limit, reject_port = 1, 0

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
            return ("127.0.0.1", "5900")

        if 1 <= reject_port <= 65535:
            return ("127.0.0.1", str(reject_port))
        return None

    def _record_failure(self):
        path = self.source + ".attempts"
        fd = os.open(path, os.O_CREAT | os.O_RDWR, 0o600)
        try:
            fcntl.flock(fd, fcntl.LOCK_EX)
            data = os.read(fd, 32)
            try:
                attempts = int(data.decode().strip() or "0")
            except ValueError:
                attempts = 0
            os.lseek(fd, 0, os.SEEK_SET)
            os.ftruncate(fd, 0)
            os.write(fd, str(attempts + 1).encode("ascii"))
        finally:
            os.close(fd)

    def _attempt_count(self):
        try:
            with open(self.source + ".attempts", encoding="ascii") as attempt_file:
                return int((attempt_file.read(32) or "0").strip())
        except (OSError, ValueError):
            return 0


def main():
    raise SystemExit("This module is loaded by websockify, not run directly")


if __name__ == "__main__":
    main()
