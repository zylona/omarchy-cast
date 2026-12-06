#!/usr/bin/env python3
"""Keep a cast session's proxy and credentials bound to its WayVNC child."""

import argparse
import os
import signal
import time
from pathlib import Path


stopping = False


def stop_handler(_signum, _frame):
    global stopping
    stopping = True


def alive(pid):
    try:
        os.kill(pid, 0)
        return Path(f"/proc/{pid}/stat").read_text().split()[2] != "Z"
    except (OSError, ValueError, IndexError):
        return False


def terminate(pid):
    try:
        # The logger may already have exited while its child remains in the
        # same process group, so signal the group even if its leader is gone.
        os.killpg(pid, signal.SIGTERM)
    except ProcessLookupError:
        pass


def group_alive(pgid):
    try:
        os.killpg(pgid, 0)
        return True
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
        pass


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--wayvnc", type=int, required=True)
    parser.add_argument("--websockify", type=int, required=True)
    parser.add_argument("--wayvnc-group", type=int, required=True)
    parser.add_argument("--websockify-group", type=int, required=True)
    parser.add_argument("--reject-viewer", type=int, required=True)
    parser.add_argument("--token", required=True)
    parser.add_argument("--pidfile", required=True)
    parser.add_argument("--runtime-web", required=True)
    parser.add_argument("--tls-dir", required=True)
    parser.add_argument("--child-pid-dir", required=True)
    parser.add_argument("--listener-fd", type=int, required=True)
    args = parser.parse_args()
    signal.signal(signal.SIGTERM, stop_handler)
    signal.signal(signal.SIGINT, stop_handler)

    # The guard holds the pre-bound loopback listener until every proxy worker
    # has exited. No unrelated process can claim the backend port in between.
    while not stopping and alive(args.wayvnc) and alive(args.websockify):
        time.sleep(0.1)

    groups = (args.websockify_group, args.wayvnc_group, args.reject_viewer)
    for pid in groups:
        terminate(pid)
    deadline = time.monotonic() + 2
    while time.monotonic() < deadline and any(group_alive(pid) for pid in groups):
        time.sleep(0.05)
    for pid in groups:
        if group_alive(pid):
            try:
                os.killpg(pid, signal.SIGKILL)
            except (ProcessLookupError, PermissionError):
                pass

    # Remove credentials only after proxy workers can no longer use them.
    for path in (Path(args.token), Path(args.token + ".attempts")):
        path.unlink(missing_ok=True)
    for path in Path(args.token).parent.glob(Path(args.token).name + ".viewer-lock-*"):
        path.unlink(missing_ok=True)
    Path(args.pidfile).unlink(missing_ok=True)
    import shutil
    shutil.rmtree(args.runtime_web, ignore_errors=True)
    shutil.rmtree(args.tls_dir, ignore_errors=True)
    for name in ("wayvnc-child.pid", "websockify-child.pid"):
        (Path(args.child_pid_dir) / name).unlink(missing_ok=True)
    os.close(args.listener_fd)


if __name__ == "__main__":
    main()
