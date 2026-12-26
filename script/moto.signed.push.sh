#!/usr/bin/env bash
# Push signed ADSP firmware (QC 7635 / SM7635 / Milos) to /vendor/firmware_mnt/image
# Usage: moto.signed.push.sh [--no-reboot] [src_dir]
#   Run from the project root containing build/ms/bin/milos.adsp.prod/splitbins/signed
#   or a directory containing signed/ (or pass src_dir explicitly).
if [ "${BASH_SOURCE[0]}" != "$0" ]; then
    echo "ERROR: don't source this script — run it directly." >&2
    return 1 2>/dev/null || exit 1
fi
set -u

IMG_DIR=/vendor/firmware_mnt/image
DEFAULT_SRC=build/ms/bin/milos.adsp.prod/splitbins/signed
DO_REBOOT=1
SRC_DIR=""

for arg in "$@"; do
    case "$arg" in
        --no-reboot) DO_REBOOT=0 ;;
        -*) echo "ERROR: unknown option '$arg'" >&2; exit 1 ;;
        *)  [ -z "$SRC_DIR" ] && SRC_DIR="$arg" ;;
    esac
done

die() { echo "" >&2; echo "ERROR: $*" >&2; exit 1; }

echo "========================================================"
echo "  ADSP Firmware Push Script for QC 7635 (SM7635 / Milos)"
echo "========================================================"

command -v adb >/dev/null 2>&1 || die "adb not found in PATH."

if [ -z "$SRC_DIR" ]; then
    if [ -d "$DEFAULT_SRC" ]; then
        SRC_DIR="$DEFAULT_SRC"
    elif [ -d "signed" ]; then
        SRC_DIR="signed"
    else
        SRC_DIR="$DEFAULT_SRC"
    fi
fi

[ -d "$SRC_DIR" ] || die "source directory '$SRC_DIR' not found (cwd: $(pwd)). Run from project root or pass src_dir."
compgen -G "$SRC_DIR/adsp*" >/dev/null || die "no adsp* firmware files found in '$SRC_DIR'."
echo "Source directory: $SRC_DIR"

echo "[1/4] Waiting for device..."
adb wait-for-device
echo "[2/4] Restarting adbd as root..."
adb root || die "adb root failed (device is probably a user build)."
adb wait-for-device
sleep 2

echo "[3/4] Remounting system partitions..."
REMOUNT_LOG=$(mktemp "${TMPDIR:-/tmp}/adb_remount_XXXXXX.log")
trap 'rm -f "$REMOUNT_LOG"' EXIT
adb remount >"$REMOUNT_LOG" 2>&1
cat "$REMOUNT_LOG"

if grep -qi "reboot" "$REMOUNT_LOG"; then
    echo ""
    echo "--------------------------------------------------------"
    echo "Device requires reboot for remount / overlayfs to take effect."
    echo "Rebooting device now, please wait..."
    echo "--------------------------------------------------------"
    adb reboot
    sleep 7
    echo "Waiting for device to restart..."
    adb wait-for-device
    echo "Restarting adbd as root after reboot..."
    adb root || die "adb root failed after reboot."
    adb wait-for-device
    sleep 2
    echo "Remounting partitions after reboot..."
    adb remount
    adb wait-for-device
fi

echo ""
echo "[4/4] Remounting /vendor/firmware_mnt as RW..."
adb shell mount -o rw,remount /vendor/firmware_mnt

echo ""
echo "Pushing ADSP firmware images from $SRC_DIR ..."
adb push "$SRC_DIR/." "$IMG_DIR/" || die "adb push failed. Nothing was rebooted."

adb shell sync
echo ""
echo "Verifying firmware files on device:"
adb shell ls -l "$IMG_DIR"/adsp*

echo ""
echo "========================================================"
echo "Firmware push completed."
if [ "$DO_REBOOT" -eq 1 ]; then
    if [ -t 0 ]; then
        echo "Press Enter to reboot device to apply new ADSP firmware (Ctrl+C to cancel)..."
        read -r
        adb reboot
    else
        echo "Non-interactive shell: reboot skipped, run 'adb reboot' manually."
    fi
else
    echo "Reboot skipped (--no-reboot). Run 'adb reboot' manually when ready."
fi
echo "========================================================"
exit 0
