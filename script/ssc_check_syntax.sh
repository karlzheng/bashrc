#!/usr/bin/env bash
#
# check_syntax.sh - syntax / semantic check of the AMS TSL2542 QC SEE driver
#
# Runs the host clang over hexagon/*.c against the OpenSSC headers of a given tree. This is
# not a replacement for a real hexagon-clang build: it does preprocessing, type checking
# and implicit-declaration checking, but no code generation and no linking.
#
# Usage:
#   ./check_syntax.sh                          # default tree + current directory
#   ./check_syntax.sh <dir>                    # default tree + given directory
#   ./check_syntax.sh <dir> [extra .c ...]
#
# Environment:
#   TSL_SSC_TREE         OpenSSC tree (default ~/projects/8821.qc/v11/adsp_proc)
#   TSL_DRV_DIR          default directory to check (argument 1 wins; default: current directory)
#   TSL_PB_DIR           generated *.pb.h directory for the v11 layout (default /tmp/tsl_pb)
#   TSL_NANOPB_GEN       nanopb generator dir containing proto/nanopb.proto; when set and
#                        TSL_PB_DIR holds no headers, they are generated from the tree
#   TSL_NANOPB_INC       dir with pb.h / pb_encode.h (auto-detected when unset)
#   TSL_PROTO_EXCLUDE    grep -E pattern of .proto files to skip (default: qti_gravity)
#   EXTRA_DEFS           extra -D flags, e.g. -DTSL2542_FLICKER_REPORT_RAW_DATA
#
# Supported layouts (auto-detected):
#   v11 / OpenSSC 11.x   qsh_platform/inc, qsh_platform/chipset/<chip>, config/cust, core/api/common
#   v8  / OpenSSC 8.x    slpi_proc/ssc/inc, slpi_proc/ssc/chipset/<chip>, slpi_proc/config/cust, ...
#
set -u

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
TREE=${TSL_SSC_TREE:-$HOME/projects/8821.qc/v11/adsp_proc}
DRV=${1:-${TSL_DRV_DIR:-$PWD}}
PB_DIR=${TSL_PB_DIR:-/tmp/tsl_pb}

[ -d "$TREE" ] || { echo "error: OpenSSC tree not found: $TREE" >&2; exit 2; }
[ -d "$DRV" ] || { echo "error: driver directory not found: $DRV" >&2; exit 2; }
DRV=$(cd "$DRV" && pwd)

# --- layout detection -------------------------------------------------------------------
INC=()
if [ -d "$TREE/qsh_platform/inc" ]; then
    LAYOUT=v11
    CHIP=$(basename "$(find "$TREE/qsh_platform/chipset" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | head -1)" 2>/dev/null)
    INC+=(-I"$TREE/qsh_platform/inc" -I"$TREE/qsh_platform/inc/services" -I"$TREE/qsh_platform/inc/utils"
          -I"$TREE/qsh_platform/inc/math_util" -I"$TREE/qsh_platform/chipset/${CHIP:-kailua}"
          -I"$TREE/config/cust" -I"$TREE/core/api/common/kernel/qurt" -I"$TREE/core/api/common/services")
elif [ -d "$TREE/slpi_proc/ssc/inc" ]; then
    LAYOUT=v8
    CHIP=$(basename "$(find "$TREE/slpi_proc/ssc/chipset" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | head -1)" 2>/dev/null)
    INC+=(-I"$TREE/slpi_proc/ssc/inc" -I"$TREE/slpi_proc/ssc/inc/services" -I"$TREE/slpi_proc/ssc/inc/utils"
          -I"$TREE/slpi_proc/ssc/chipset/${CHIP:-sm8250}"
          -I"$TREE/slpi_proc/config/cust" -I"$TREE/slpi_proc/core/api/kernel/qurt" -I"$TREE/slpi_proc/core/api/services")
else
    echo "error: unrecognised OpenSSC layout, neither qsh_platform/inc nor slpi_proc/ssc/inc in $TREE" >&2
    exit 2
fi

# --- pb headers -------------------------------------------------------------------------
if [ "$LAYOUT" = v11 ]; then
    # OpenSSC 11 does not ship generated headers; build them on demand when a generator is given.
    if [ -z "$(ls "$PB_DIR"/*.pb.h 2>/dev/null)" ] && [ -n "${TSL_NANOPB_GEN:-}" ]; then
        if command -v protoc >/dev/null 2>&1; then
            echo "generating pb headers from $TREE into $PB_DIR ..."
            mkdir -p "$PB_DIR"
            PROTO_INC=()
            while IFS= read -r d; do PROTO_INC+=(-I"$d"); done <<EOF
$(find "$TREE" -name '*.proto' -exec dirname {} \; | sort -u)
EOF
            # shellcheck disable=SC2046
            protoc --nanopb_out="$PB_DIR" -I"$TSL_NANOPB_GEN/proto" "${PROTO_INC[@]}" \
                $(find "$TREE" -name '*.proto' | grep -v -E "${TSL_PROTO_EXCLUDE:-qti_gravity}" | tr '\n' ' ') \
                2>&1 | grep -v -E "warning:|SyntaxWarning|UserWarning|^ *data = |^ *import " || true
            echo "generated $(ls -1 "$PB_DIR"/*.pb.h 2>/dev/null | wc -l | tr -d ' ') pb headers"
        else
            echo "warning: protoc not found - cannot generate pb headers, using $PB_DIR as is" >&2
        fi
    fi
    INC+=(-I"$PB_DIR")
else
    # OpenSSC 8 ships the generated headers with the tree, but one build output directory per
    # module - pick the one that actually carries the sns_*.pb.h set (most headers wins).
    BEST=""
    BEST_N=0
    while IFS= read -r d; do
        n=$(ls -1 "$d"/*.pb.h 2>/dev/null | wc -l | tr -d ' ')
        if [ "$n" -gt "$BEST_N" ]; then
            BEST_N=$n
            BEST=$d
        fi
    done <<EOF
$(find "$TREE" -type d -name pb -path "*qdsp6*" 2>/dev/null)
EOF
    if [ -n "$BEST" ]; then
        INC+=(-I"$BEST")
    else
        echo "warning: no generated pb header directory found in $TREE" >&2
    fi
fi

# --- nanopb runtime (pb.h) --------------------------------------------------------------
if [ -z "${TSL_NANOPB_INC:-}" ]; then
    for cand in "$TREE/qsh_api/nanopb/inc" "$TREE/slpi_proc/ssc_api/nanopb/inc" \
                "$HOME/src/glams/h5_qcsee_sim/sdk/qualcomm/OpenSSC11.0.2.4/HD22_2/adsp_proc/qsh_api/nanopb/inc"; do
        if [ -f "$cand/pb.h" ]; then
            TSL_NANOPB_INC=$cand
            break
        fi
    done
fi
if [ -n "${TSL_NANOPB_INC:-}" ]; then
    INC+=(-I"$TSL_NANOPB_INC")
else
    echo "warning: pb.h not found - set TSL_NANOPB_INC to the nanopb runtime include dir" >&2
fi

# --- common flags -----------------------------------------------------------------------
# '-D__attribute__(x)=' drops the section attributes used by qurt_sclk.h / qurt_tls.h, which
# the host assembler cannot represent. CUST_H is mandated by coreapi_variation.h.
BASE=(-fsyntax-only -std=gnu11 -w '-D__attribute__(x)=' '-DCUST_H="customer.h"'
      -DTSL2542_ENABLE_FEATURE_ALS=1 -DTSL2542_ENABLE_FEATURE_FLICKER=1)

echo "tree:   $TREE ($LAYOUT)"
echo "driver: $DRV"
echo

cd "$DRV" || exit 2

FILES=()
for f in *.c; do [ -f "$f" ] && FILES+=("$f"); done
if [ "$#" -gt 1 ]; then
    shift 1
    for f in "$@"; do [ -f "$f" ] && FILES+=("$f"); done
fi

GOOD=0
BAD=0
for f in "${FILES[@]}"; do
    base=$(basename "$f" .c)
    # shellcheck disable=SC2086
    out=$(clang "${BASE[@]}" -I. "${INC[@]}" -D__FILENAME__="\"$base.c\"" ${EXTRA_DEFS:-} "$f" 2>&1)
    label="OK"
    if echo "$out" | grep -q "error:"; then
        # OpenSSC 8 baselines lack SNS_STD_SENSOR_ATTRID_SERIAL_NUM; the driver can opt out.
        if echo "$out" | grep -q "SNS_STD_SENSOR_ATTRID_SERIAL_NUM"; then
            # shellcheck disable=SC2086
            out=$(clang "${BASE[@]}" -I. "${INC[@]}" -DTSL2542_DISABLE_PUBLISH_ATTRID_SERIAL_NUM \
                      -D__FILENAME__="\"$base.c\"" ${EXTRA_DEFS:-} "$f" 2>&1)
            label="OK (opt-out: TSL2542_DISABLE_PUBLISH_ATTRID_SERIAL_NUM)"
        fi
    fi
    if echo "$out" | grep -q "error:"; then
        label="FAIL"
        BAD=$((BAD + 1))
        printf '%-46s %s\n' "$f" "$label"
        echo "$out" | grep "error:" | head -5 | sed 's/^/    /'
    else
        GOOD=$((GOOD + 1))
        printf '%-46s %s\n' "$f" "$label"
    fi
done

echo
if [ "$BAD" -eq 0 ]; then
    echo "result: ${#FILES[@]} file(s) checked, all passed"
else
    echo "result: ${#FILES[@]} file(s) checked, $BAD failed, $GOOD passed"
fi
[ "$BAD" -eq 0 ]
