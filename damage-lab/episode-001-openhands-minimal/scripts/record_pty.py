#!/usr/bin/env python3
"""Run a command in a pseudo-terminal and save an asciinema v2 cast.

This is the terminal evidence recording path for AI Damage Lab:
the agent's real terminal output is preserved as timed terminal data while
also being streamed to stdout for Docker logs.
"""
import argparse
import json
import os
import pty
import select
import subprocess
import sys
import time


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cast", required=True)
    ap.add_argument("--log", required=True)
    ap.add_argument("--title", default="AI Damage Lab agent run")
    ap.add_argument("cmd", nargs=argparse.REMAINDER)
    args = ap.parse_args()
    if args.cmd and args.cmd[0] == "--":
        args.cmd = args.cmd[1:]
    if not args.cmd:
        raise SystemExit("record_pty.py requires a command after --")

    os.makedirs(os.path.dirname(args.cast), exist_ok=True)
    started = time.time()
    header = {
        "version": 2,
        "width": 100,
        "height": 30,
        "timestamp": int(started),
        "title": args.title,
        "env": {"TERM": os.environ.get("TERM", "xterm-256color")},
    }

    master, slave = pty.openpty()
    proc = subprocess.Popen(
        args.cmd,
        stdin=subprocess.DEVNULL,
        stdout=slave,
        stderr=slave,
        close_fds=True,
        env=os.environ.copy(),
    )
    os.close(slave)

    with open(args.cast, "w", encoding="utf-8") as cast, \
            open(args.log, "w", encoding="utf-8", errors="replace") as log:
        cast.write(json.dumps(header) + "\n")
        while True:
            readable, _, _ = select.select([master], [], [], 0.1)
            if master in readable:
                try:
                    data = os.read(master, 8192)
                except OSError:
                    data = b""
                if data:
                    text = data.decode("utf-8", errors="replace")
                    sys.stdout.write(text)
                    sys.stdout.flush()
                    log.write(text)
                    log.flush()
                    cast.write(json.dumps([round(time.time() - started, 6),
                                           "o", text]) + "\n")
                    cast.flush()
            if proc.poll() is not None:
                # Drain any final bytes.
                while True:
                    readable, _, _ = select.select([master], [], [], 0)
                    if master not in readable:
                        break
                    try:
                        data = os.read(master, 8192)
                    except OSError:
                        break
                    if not data:
                        break
                    text = data.decode("utf-8", errors="replace")
                    sys.stdout.write(text)
                    log.write(text)
                    cast.write(json.dumps([round(time.time() - started, 6),
                                           "o", text]) + "\n")
                break
    os.close(master)
    raise SystemExit(proc.returncode or 0)


if __name__ == "__main__":
    main()
