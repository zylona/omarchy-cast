#!/usr/bin/env python3
"""Run a child and continuously rotate its combined output log."""

import os
import subprocess
import sys
from pathlib import Path

LIMIT = 2 * 1024 * 1024
BACKUPS = 3


def rotate(path):
    for index in range(BACKUPS, 0, -1):
        target = Path(f"{path}.{index}")
        source = path if index == 1 else Path(f"{path}.{index - 1}")
        if index == BACKUPS:
            target.unlink(missing_ok=True)
        if source.exists():
            source.replace(target)


def main():
    args = sys.argv[2:]
    pass_fds = []
    pid_file = None
    while args and args[0] in ("--pass-fd", "--pid-file"):
        option = args[0]
        if len(args) < 2:
            raise SystemExit(f"{option} requires a value")
        if option == "--pass-fd":
            try:
                pass_fds.append(int(args[1]))
            except ValueError:
                raise SystemExit("--pass-fd requires a descriptor number")
        else:
            pid_file = Path(args[1])
        args = args[2:]
    if len(args) < 2 or args[0] != "--":
        raise SystemExit("usage: capped_log.py LOG_FILE [--pass-fd FD]... -- COMMAND...")
    path = Path(sys.argv[1])
    command = args[1:]
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("ab", buffering=0) as log:
        process = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, pass_fds=tuple(pass_fds))
        if pid_file:
            pid_file.parent.mkdir(parents=True, exist_ok=True)
            pid_file.write_text(str(process.pid))
        while True:
            chunk = process.stdout.read(8192)
            if not chunk:
                break
            if log.tell() + len(chunk) > LIMIT:
                log.close()
                rotate(path)
                log = path.open("ab", buffering=0)
            log.write(chunk)
        return process.wait()


if __name__ == "__main__":
    raise SystemExit(main())
