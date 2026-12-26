#!/usr/bin/env bash
# ts_ms — prepend a millisecond timestamp to every line read from stdin.
#
# Usage:
#   grep PATTERN file | ts_ms
#   tail -f log | ts_ms
#
# Works on stock macOS (BSD date has no %N, so python3 is used instead).

exec python3 -u -c '
import sys, time

for line in sys.stdin:
    t = time.time()
    ts = time.strftime("%Y-%m-%d %H:%M:%S", time.localtime(t)) + f".{int(t % 1 * 1000):03d}"
    sys.stdout.write(f"{ts} {line}")
'
