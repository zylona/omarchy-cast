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
    if len(sys.argv) < 3 or sys.argv[2] != "--":
        raise SystemExit("usage: capped_log.py LOG_FILE -- COMMAND...")
    path = Path(sys.argv[1])
    command = sys.argv[3:]
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("ab", buffering=0) as log:
        process = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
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
