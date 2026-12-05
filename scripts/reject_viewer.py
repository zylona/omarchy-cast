#!/usr/bin/env python3
"""Tiny RFB endpoint that explains when the configured viewer limit is full."""

import socket
import struct
import sys
import threading

REASON = "Omarchy Cast: viewer limit reached. Try again after another viewer disconnects."


def serve(client):
    with client:
        try:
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
    server.listen(32)
    print(server.getsockname()[1], flush=True)
    while True:
        client, _ = server.accept()
        threading.Thread(target=serve, args=(client,), daemon=True).start()


if __name__ == "__main__":
    main()
