#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Strip the duplicated / redundant half of every record in a QXDM text log.

QXDM's plain-text export prints one record in one (very long) line, twice:

    [ 125/   3] MSG 00:05:54.577500 SENSOR EXT/Error [sns_tcs3750_shim_island.c  631] text
      <hex payload>
      00:05:54:578   sns_tcs3750_shim_island.c 00631  <same text again>  <col>  <port banner>

This script keeps exactly one readable copy of each record and drops the rest
(0x hex dump, repeated text, the trailing numeric column, the "Qualcomm HS-USB
Diagnostics ..." banner). Every record type is handled: LOG / DIAG / SUBSYS
payloads are cut too; hex numbers quoted inside the text (e.g. "DSP: 0xDEAD")
are kept.

Usage
-----
    python3 strip_qc_log.py QC_log.txt              # -> QC_log_clean.txt
    python3 strip_qc_log.py QC_log.txt -o out.txt
    python3 strip_qc_log.py QC_log.txt -o -         # to stdout
    python3 strip_qc_log.py QC_log.txt --keep-payload   # keep the 0x dumps
    python3 strip_qc_log.py QC_log.txt --tidy       # tidy header widths
    python3 strip_qc_log.py QC_log.txt --stats

Exit codes: 0 ok, 2 unreadable input / bad arguments.
"""

from __future__ import annotations

import argparse
import os
import re
import sys

# ---------------------------------------------------------------- patterns ---

# Header of a sensor-hub MSG record up to (not including) the message text.
MSG_HEADER = re.compile(
    r"^\[\s*\d+/\s*\d+\]\s+MSG\s+\d{2}:\d{2}:\d{2}\.\d+\s+"
    r"(?:SNS|SENSOR)[A-Z ]*/\w+\s+\[\s*[\w.\-]+\.c\s+\d+\]\s*"
)

# A payload dump: a space, "0x", then a run of hex digits (may be empty for a
# record with no payload, e.g. "Reserved   0x        0   0  0").
HEX_PAYLOAD = re.compile(r"\s0x[0-9a-fA-F]{12,}")
PAYLOAD_TOKEN = re.compile(r"\s0x[0-9a-fA-F]*")

# Start of the repeated block: HH:MM:SS:mmm (fraction trims trailing zeros,
# 1-4 digits), then either "file.c 00123" (MSG) or the port banner (LOG).
DUP_STAMP_FILE = re.compile(r"\s\d{2}:\d{2}:\d{2}:\d{1,4}\s+[\w.\-]+\.c\s+\d+\s{2,}")
DUP_STAMP_ANY = re.compile(r"\s\d{2}:\d{2}:\d{2}:\d{1,4}\s{2,}")

# Trailing QXDM port banner — pure noise.
PORT_BANNER = re.compile(r"\s{2,}[\d ]{0,8}Qualcomm\s+HS-USB.*$")

# Header cosmetics (only used with --tidy).
HDR_INDEX = re.compile(r"^\[[\s0-9x/]+\]")
HDR_FILE = re.compile(r"\[\s*([\w.\-]+\.c)\s+(\d+)\]")

# Lines whose whole content is a payload length ("… Length:   45" once the
# 0x dump is gone) carry no message, so they get dropped.
TRANSPORT_HEAD = re.compile(r"^\[[^\]]*\]\s+(?:LOG|DIAG|SUBSYS|EVENT|STRING)\s")
STUB_TAIL = re.compile(r"Length:\s*\d+\s*$")


def _msg_text_span(line: str):
    """For an MSG record return (header_end, payload_start, repeated_text).

    repeated_text is the decoded copy of the message (empty when absent).
    """
    m = MSG_HEADER.match(line)
    if not m:
        return None
    hdr_end = m.end()
    m_hex = HEX_PAYLOAD.search(line, hdr_end)
    cut = m_hex.start() if m_hex else len(line)

    msg = ""
    m_dup = DUP_STAMP_FILE.search(line, cut)
    if m_dup:
        msg = line[m_dup.end():]
        msg = re.split(r"\s+Qualcomm\b", msg)[0]          # drop the banner
        msg = re.sub(r"\s+\d{1,4}$", "", msg).rstrip()   # drop trailing column
    return hdr_end, cut, msg


def strip_tail(line: str, keep_payload: bool = False,
               keep_column: bool = False) -> str:
    """Return *line* (one QXDM record) with its redundant half removed."""
    line = line.rstrip("\r\n")

    # --- sensor-hub MSG record: keep header + one copy of the message ------
    span = _msg_text_span(line)
    if span:
        hdr_end, cut, dup_text = span
        head = line[hdr_end:cut].rstrip()
        # Drop the stray numeric column QXDM appends after the message, but
        # only when the decoded copy proves it is not part of the message.
        if dup_text and head != dup_text and not keep_column:
            if head.startswith(dup_text):
                tail = head[len(dup_text):].strip()
                if tail.isdigit() and len(tail) <= 4:
                    head = dup_text
        return (line[:hdr_end] + head).rstrip()

    # --- transport records (LOG / DIAG / SUBSYS / EVENT / STRING) ----------
    # Cut the repeated block / port banner first, then the 0x payload that
    # precedes it. The payload is the LAST " 0x..." token, so hex numbers
    # quoted inside the record text (e.g. "Vocoder DSP: 0xDEAD") survive.
    cuts = []
    for pat in (DUP_STAMP_FILE, DUP_STAMP_ANY, PORT_BANNER):
        m = pat.search(line)
        if m:
            cuts.append(m.start())
    head = line[:min(cuts)] if cuts else line

    if not keep_payload:
        body = head.find("]") + 1              # never touch the "[0x19D9]" tag
        last = None
        for m in PAYLOAD_TOKEN.finditer(head, max(body, 0)):
            last = m
        if last:
            head = head[:last.start()]
    head = PORT_BANNER.sub("", head)
    return head.rstrip()


def tidy_header(line: str) -> str:
    """Cosmetic only: uniform header widths, `file.c:631` instead of padded."""
    m = HDR_INDEX.match(line)
    if m:
        line = re.sub(r"\s+", "", m.group(0)) + line[m.end():]
    return HDR_FILE.sub(
        lambda g: "[%s:%s]" % (g.group(1), g.group(2).lstrip("0") or "0"), line)


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(
        description="Remove the duplicated decoded half from a QXDM text log.")
    ap.add_argument("input", help="QXDM/QCAT text export (.txt/.log)")
    ap.add_argument("-o", "--output", default=None,
                    help="output path (default: <input>_clean.txt; '-' = stdout)")
    ap.add_argument("--keep-payload", action="store_true",
                    help="keep the 0x... payload of LOG/DIAG/SUBSYS records")
    ap.add_argument("--tidy", action="store_true",
                    help="normalise header spacing ([ 125/   3] -> [125/3], "
                         "[sns_x.c    631] -> [sns_x.c:631])")
    ap.add_argument("--keep-column", action="store_true",
                    help="keep the stray numeric column QXDM puts after the message")
    ap.add_argument("--stats", action="store_true", help="print a size summary")
    ap.add_argument("--keep-stubs", action="store_true",
                    help="keep payload-only lines that are left as 'Length: 45'")
    ap.add_argument("--drop", action="append", default=[], metavar="REGEX",
                    help="also drop any line matching REGEX (repeatable)")
    args = ap.parse_args(argv)

    src = args.input
    if not os.path.isfile(src):
        print("error: no such file: %s" % src, file=sys.stderr)
        return 2

    if args.output == "-":
        out, dst, close = sys.stdout, "<stdout>", False
    else:
        dst = args.output or os.path.splitext(src)[0] + "_clean.txt"
        out, close = open(dst, "w", encoding="utf-8", newline="\n"), True

    n_in = n_out = 0
    bytes_in = bytes_out = 0
    empty = stubs = dropped = 0
    drop_res = [re.compile(p) for p in args.drop]
    try:
        with open(src, "r", encoding="utf-8", errors="replace", newline="") as fh:
            for line in fh:
                n_in += 1
                bytes_in += len(line)
                clean = strip_tail(line, keep_payload=args.keep_payload,
                                   keep_column=args.keep_column)
                if args.tidy:
                    clean = tidy_header(clean)
                if not clean:
                    empty += 1
                    continue
                # payload-only leftovers such as "… Length:   45"
                if (not args.keep_stubs) and TRANSPORT_HEAD.match(clean) \
                        and STUB_TAIL.search(clean):
                    stubs += 1
                    continue
                if any(r.search(clean) for r in drop_res):
                    dropped += 1
                    continue
                out.write(clean + "\n")
                n_out += 1
                bytes_out += len(clean) + 1
    finally:
        if close:
            out.close()

    if args.stats:
        ratio = (bytes_out / bytes_in * 100.0) if bytes_in else 0.0
        print("input : %s  (%d lines, %.1f MB)" % (src, n_in, bytes_in / 1e6),
              file=sys.stderr)
        print("output: %s  (%d lines, %.1f MB, %.0f%% of input)"
              % (dst, n_out, bytes_out / 1e6, ratio), file=sys.stderr)
        if empty:
            print("dropped %d empty lines" % empty, file=sys.stderr)
        if stubs:
            print("dropped %d payload-only 'Length: N' lines" % stubs, file=sys.stderr)
        if dropped:
            print("dropped %d lines matching --drop" % dropped, file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
