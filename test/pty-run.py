#!/usr/bin/env python3
"""Run `bash <script>` under a real pty, feed input after a delay, capture output.
Usage: pty-run.py <script> <input> <delay> <env key=value>...
"""
import os
import pty
import select
import sys
import time

script, feed, delay = sys.argv[1], sys.argv[2], float(sys.argv[3])
env = dict(os.environ)
for kv in sys.argv[4:]:
    k, _, v = kv.partition("=")
    env[k] = v

pid, fd = pty.fork()
if pid == 0:
    os.execve("/bin/bash", ["/bin/bash", script], env)

out = b""
start = time.time()
fed = False
status = None
while time.time() - start < 25:
    r, _, _ = select.select([fd], [], [], 0.3)
    if fd in r:
        try:
            data = os.read(fd, 4096)
        except OSError:
            break
        if not data:
            break
        out += data
    if not fed and time.time() - start > delay:
        try:
            os.write(fd, feed.encode())
        except OSError:
            pass
        fed = True
    # child exited?
    try:
        p, s = os.waitpid(pid, os.WNOHANG)
        if p == pid:
            status = s
            # drain remaining output
            while True:
                r, _, _ = select.select([fd], [], [], 0.2)
                if fd not in r:
                    break
                try:
                    d = os.read(fd, 4096)
                except OSError:
                    break
                if not d:
                    break
                out += d
            break
    except ChildProcessError:
        break
else:
    os.kill(pid, 9)
    try:
        _, status = os.waitpid(pid, 0)
    except ChildProcessError:
        pass

sys.stdout.buffer.write(out)
if status is None:
    sys.exit(124)
sys.exit(os.waitstatus_to_exitcode(status) if hasattr(os, "waitstatus_to_exitcode") else 0)
