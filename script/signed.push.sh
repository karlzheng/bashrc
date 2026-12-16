#!/usr/bin/env bash
# Push signed ADSP firmware to /vendor/firmware_mnt/image
# Usage: push.sh          (run in the directory containing the firmware files)
#        push.sh --no-reboot  (skip the final reboot)
if [ "${BASH_SOURCE[0]}" != "$0" ]; then
    echo "ERROR: don't source this script — run it:  push.sh" >&2
    return 1 2>/dev/null || exit 1
fi
set -u

IMG_DIR=/vendor/firmware_mnt/image
DO_REBOOT=1
[ "${1:-}" = "--no-reboot" ] && DO_REBOOT=0

die() { echo "" >&2; echo "ERROR: $*" >&2; exit 1; }

# ---------- 0. pre-flight ----------
command -v adb >/dev/null 2>&1 || die "adb not found in PATH (install platform-tools)."

echo "=== ADB PUSH from $(pwd) ==="

adb get-state >/dev/null 2>&1 || die "no adb device online. Check USB cable and USB debugging."

# ---------- 1. adb root ----------
adb root || die "adb root failed (device is probably a user build)."
adb wait-for-device
adb shell id 2>/dev/null | grep -q 'uid=0' || die "shell is not root after 'adb root'."

# ---------- 2. remount rw, verify writability (reboot once for overlayfs) ----------
echo "Remounting partitions rw..."
adb remount || echo "WARN: 'adb remount' returned an error, checking write access directly..."
adb wait-for-device
adb shell mount -o rw,remount /vendor/firmware_mnt >/dev/null 2>&1 || true

if ! adb shell "touch $IMG_DIR/.wtest && rm -f $IMG_DIR/.wtest" >/dev/null 2>&1; then
    echo "$IMG_DIR is still read-only, rebooting to apply the overlayfs remount..."
    adb reboot
    adb wait-for-device
    adb root || die "adb root failed after reboot."
    adb wait-for-device
    adb shell id 2>/dev/null | grep -q 'uid=0' || die "shell is not root after reboot."
    adb remount || echo "WARN: 'adb remount' returned an error after reboot."
    adb wait-for-device
    adb shell mount -o rw,remount /vendor/firmware_mnt >/dev/null 2>&1 || true
fi

if ! adb shell "touch $IMG_DIR/.wtest && rm -f $IMG_DIR/.wtest" >/dev/null 2>&1; then
    die "$IMG_DIR is not writable (remount failed even after reboot)."
fi

# ---------- 3. collect payload (skip these scripts) ----------
[ -f ./adsp.mdt ] || die "adsp.mdt not found in $(pwd) — run this from the signed firmware directory."

files=()
while IFS= read -r -d '' f; do
    files+=("$f")
done < <(find . -maxdepth 1 -type f ! -name '*.bat' ! -name '*.sh' ! -name '.*' -print0)

[ ${#files[@]} -gt 0 ] || die "no firmware files found in $(pwd)."

echo "Files to push: ${#files[@]}"

# ---------- 4. push ----------
fail=0
for f in "${files[@]}"; do
    name=${f#./}
    if ! adb push "$f" "$IMG_DIR/$name" >/dev/null 2>&1; then
        echo "  FAIL  $name"
        fail=$((fail + 1))
    fi
done

if [ "$fail" -ne 0 ]; then
    adb shell sync
    die "$fail file(s) failed to push. Nothing was rebooted."
fi
echo "Push OK: ${#files[@]}/${#files[@]}"

# ---------- 5. verify on device ----------
echo ""
echo "--- device listing ---"
adb shell ls -la "$IMG_DIR/adsp.mdt" "$IMG_DIR/adsp.b00" "$IMG_DIR/adsp.b01" "$IMG_DIR/adsp_dtb.mdt"
echo ""
echo "--- size check (local vs device, bytes) ---"
bad=0
for f in adsp.mdt adsp.b00 adsp.b01 adsp_dtb.mdt; do
    [ -f "$f" ] || continue
    l=$(wc -c <"$f" | tr -d ' ')
    d=$(adb shell stat -c %s "$IMG_DIR/$f" 2>/dev/null | tr -d '\r\n ')
    if [ "$l" = "$d" ]; then
        echo "  OK    $f ($l)"
    else
        echo "  DIFF  $f local=$l device=${d:-?}"
        bad=$((bad + 1))
    fi
done

adb shell sync

if [ "$bad" -ne 0 ]; then
    echo ""
    echo "WARN: $bad file(s) differ in size, check the transfer before rebooting."
fi

# ---------- 6. reboot ----------
if [ "$DO_REBOOT" -eq 1 ]; then
    echo ""
    ans=""
    if [ -t 0 ]; then
        read -r -p "Push done. Reboot now? [Y/n] " ans
    else
        echo "Non-interactive shell: reboot skipped, run 'adb reboot' manually."
    fi
    case "$ans" in
        ""|y|Y) adb reboot ;;
        *)      echo "Skipped reboot. Run 'adb reboot' manually when ready." ;;
    esac
else
    echo ""
    echo "Skipped reboot (--no-reboot). Run 'adb reboot' manually when ready."
fi

echo "=== DONE ==="
exit 0
