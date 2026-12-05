#!/usr/bin/env python3
"""Tiny RFB endpoint that explains when the configured viewer limit is full."""

import socket
import struct
import sys
import threading
from concurrent.futures import ThreadPoolExecutor

REASON = "Omarchy Cast: viewer limit reached. Try again after another viewer disconnects."
MAX_WORKERS = 8
HANDSHAKE_TIMEOUT = 3


def serve(client):
    with client:
        try:
            client.settimeout(HANDSHAKE_TIMEOUT)
            client.sendall(b"RFB 003.008\n")
            if len(client.recv(12)) != 12:
                return
            client.sendall(b"\x01\x01")
            if client.recv(1) != b"\x01":
                return
            reason = REASON.encode("utf-8")
            client.sendall(struct.pack(">II", 1, len(reason)) + reason)
        except OSError:
            pass


def main():
    server = socket.socket()
    server.bind(("127.0.0.1", 0))
    server.listen(MAX_WORKERS)
    workers = ThreadPoolExecutor(max_workers=MAX_WORKERS, thread_name_prefix="cast-reject")
    slots = threading.BoundedSemaphore(MAX_WORKERS)
    print(server.getsockname()[1], flush=True)
    while True:
        client, _ = server.accept()
        if not slots.acquire(blocking=False):
            client.close()
            continue
        def finish(sock=client):
            try:
                serve(sock)
            finally:
                slots.release()
        workers.submit(finish)


if __name__ == "__main__":
    main()
