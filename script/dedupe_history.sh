#!/bin/bash
# Deduplicate a bash or zsh history file: trim trailing whitespace, keep the
# most recent occurrence of each command, write back atomically with mode 0600.

set -u

hf="${1:-}"
if [ -z "$hf" ] || [ ! -f "$hf" ]; then
	exit 0
fi

lockdir="${hf}.dedupe.lock"
got_lock=0
for _ in 1 2 3 4 5 6 7 8 9 10; do
	if mkdir "$lockdir" 2>/dev/null; then
		got_lock=1
		break
	fi
	sleep 0.05
done
if [ "$got_lock" -ne 1 ]; then
	exit 0
fi
trap 'rmdir "$lockdir" 2>/dev/null || true' EXIT

tmp="${hf}.dedupe.tmp.$$"
awk '
{
	line = $0
	if (line ~ /^#[0-9]+$/) next
	if (line ~ /^: [0-9]+:[0-9]+;/) {
		pos = index(line, ";")
		cmd = substr(line, pos + 1)
	} else {
		cmd = line
	}
	sub(/[ \t\r]+$/, "", cmd)
	if (cmd ~ /^[ \t]*$/) next
	cmds[++n] = cmd
	last[cmd] = n
}
END {
	for (i = 1; i <= n; i++) {
		if (last[cmds[i]] == i) print cmds[i]
	}
}
' "$hf" > "$tmp" 2>/dev/null

if [ -s "$tmp" ]; then
	chmod 600 "$tmp"
	mv -f "$tmp" "$hf"
else
	rm -f "$tmp"
fi
exit 0
