#!/usr/bin/env bash
#
# ssc_check_syntax.sh - syntax / semantic check of a QC SEE driver
#
# Runs the host clang over hexagon/*.c against the OpenSSC headers of a given tree. This is
# not a replacement for a real hexagon-clang build: it does preprocessing, type checking
# and implicit-declaration checking, but no code generation and no linking.
#
# Usage:
#   ssc_check_syntax.sh                        # default tree + current directory
#   ssc_check_syntax.sh <dir>                  # default tree + given directory
#   ssc_check_syntax.sh <dir> [extra .c ...]
#
# When <dir> is a driver package root, its hexagon/ (C), pb/ (proto) and registry/ (JSON)
# subdirectories are checked as well. Driver-local directories containing *.h files are
# added to the include path. -D macros are read from build/*.scons (cflags and
# CPPDEFINES); EXTRA_DEFS can still override them.
#
# Environment:
#   TSL_SSC_TREE         OpenSSC tree (default ~/projects/8821.qc/v11/adsp_proc)
#   TSL_DRV_DIR          default directory to check (argument 1 wins; default: current directory)
#   TSL_PB_DIR           generated *.pb.h directory for the v11 layout (default /tmp/tsl_pb)
#   TSL_NANOPB_GEN       nanopb generator dir containing proto/nanopb.proto (auto-detected
#                        from the protoc-gen-nanopb wrapper / the tree when unset)
#   TSL_NANOPB_INC       dir with pb.h / pb_encode.h (auto-detected when unset)
#   TSL_PROTO_EXCLUDE    grep -E pattern of .proto files to skip (default: qti_gravity)
#   EXTRA_DEFS           extra -D flags, e.g. -DTSL2542_FLICKER_REPORT_RAW_DATA
#
# Supported layouts (auto-detected):
#   v11 / OpenSSC 11.x   qsh_platform/inc, qsh_platform/chipset/<chip>, config/cust, core/api/common
#   v8  / OpenSSC 8.x    slpi_proc/ssc/inc, slpi_proc/ssc/chipset/<chip>, slpi_proc/config/cust, ...
#
set -u

# protoc and protoc-gen-nanopb may live in ~/.local/bin, which non-interactive shells often lack
export PATH="$HOME/.local/bin:$PATH"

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
    # OpenSSC 11 does not ship generated headers; build them from the tree's and customer
    # stubs' .proto files on demand. The nanopb generator is auto-detected when
    # TSL_NANOPB_GEN is unset: from the protoc-gen-nanopb wrapper (it embeds the generator
    # path), or from the tree itself.
    if [ -n "${TSL_NANOPB_GEN:-}" ]; then
        if [ ! -f "$TSL_NANOPB_GEN/proto/nanopb.proto" ]; then
            echo "error: TSL_NANOPB_GEN has no proto/nanopb.proto: $TSL_NANOPB_GEN" >&2
            exit 2
        fi
    else
        for cand in "$HOME/.local/bin/protoc-gen-nanopb" "$(command -v protoc-gen-nanopb 2>/dev/null)" \
                    "$TREE"/qsh_api/nanopb/nanopb-*/generator; do
            if [ -f "$cand" ] && [ ! -d "$cand" ]; then
                g=$(sed -n 's/^GEN *= *"\(.*\)"/\1/p' "$cand" 2>/dev/null | head -1)
                if [ -n "$g" ] && [ -f "$g/proto/nanopb.proto" ]; then
                    TSL_NANOPB_GEN=$g
                    break
                fi
            elif [ -d "$cand" ] && [ -f "$cand/proto/nanopb.proto" ]; then
                TSL_NANOPB_GEN=$cand
                break
            fi
        done
    fi
    PROTO_FILES=$(find "$TREE" -name '*.proto' | grep -v -E "${TSL_PROTO_EXCLUDE:-qti_gravity}")
    if [ -d "$HOME/tmp/ssc_stubs" ]; then
        PROTO_FILES="$PROTO_FILES
$(find "$HOME/tmp/ssc_stubs" -maxdepth 1 -name '*.proto')"
    fi
    N_PROTO=$(printf '%s\n' "$PROTO_FILES" | sed '/^$/d' | wc -l | tr -d ' ')
    N_PB=$(ls -1 "$PB_DIR"/*.pb.h 2>/dev/null | wc -l | tr -d ' ')
    if [ "$N_PB" -lt "$N_PROTO" ]; then
        if ! command -v protoc >/dev/null 2>&1; then
            echo "error: protoc not found and $PB_DIR holds only $N_PB of $N_PROTO pb headers" >&2
            echo "       install protoc, or prefill $PB_DIR / point TSL_PB_DIR at a full set" >&2
            exit 2
        fi
        if [ -z "${TSL_NANOPB_GEN:-}" ]; then
            echo "error: $PB_DIR holds only $N_PB of $N_PROTO pb headers and no nanopb generator was found" >&2
            echo "       set TSL_NANOPB_GEN to the generator dir (the one containing proto/nanopb.proto)" >&2
            exit 2
        fi
        echo "generating pb headers from $TREE into $PB_DIR ..."
        mkdir -p "$PB_DIR"
        PROTO_INC=()
        while IFS= read -r d; do PROTO_INC+=(-I"$d"); done <<EOF
$(find "$TREE" -name '*.proto' -exec dirname {} \; | sort -u)
$(find "$HOME/tmp/ssc_stubs" -maxdepth 1 -type d 2>/dev/null)
EOF
        # shellcheck disable=SC2046

        protoc --nanopb_out="$PB_DIR" -I"$TSL_NANOPB_GEN/proto" "${PROTO_INC[@]}" \
            $(printf '%s\n' "$PROTO_FILES" | tr '\n' ' ') \
            2>&1 | grep -v -E "warning:|SyntaxWarning|UserWarning|^ *data = |^ *import " || true
        echo "generated $(ls -1 "$PB_DIR"/*.pb.h 2>/dev/null | wc -l | tr -d ' ') pb headers"
        if [ -z "$(ls "$PB_DIR"/*.pb.h 2>/dev/null)" ]; then
            echo "error: pb header generation produced nothing - check TSL_NANOPB_GEN=$TSL_NANOPB_GEN" >&2
            exit 2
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

# --- customer-only header and proto stubs -----------------------------------------------
# Some customer trees (e.g. moto) ship private definitions such as mot_util.h that driver
# packages reference but cannot redistribute. Stubs in ~/tmp/ssc_stubs keep the host syntax
# check working; headers are appended last so a real header in the SSC tree always wins,
# while protos are generated into PB_DIR with the OpenSSC protos above.
if [ -f "$HOME/tmp/ssc_stubs/mot_util.h" ]; then
    INC+=(-I"$HOME/tmp/ssc_stubs")
fi

# --- driver-local header dirs -------------------------------------------------------------
DRV_INC=()
while IFS= read -r d; do
    [ -n "$d" ] && DRV_INC+=(-I"$d")
done < <(find "$DRV" -name '*.h' -exec dirname {} \; 2>/dev/null | sort -u)

# --- common flags -----------------------------------------------------------------------
# '-D__attribute__(x)=' drops the section attributes used by qurt_sclk.h / qurt_tls.h, which
# the host assembler cannot represent. CUST_H is mandated by coreapi_variation.h.
BASE=(-fsyntax-only -std=gnu11 -w '-D__attribute__(x)=' '-DCUST_H="customer.h"')
if [ -f "$HOME/tmp/ssc_stubs/mot_proximity_recal.pb.h" ]; then
    BASE+=(-include "$HOME/tmp/ssc_stubs/mot_proximity_recal.pb.h")
fi

# --- macros from build/*.scons ------------------------------------------------------------
# Take -D flags from cflags and entries from CPPDEFINES. Items guarded by a positive
# `if 'X' in env:` check stay off by default; `not in env` / unconditional ones stay on.
SCONS_DEFS=()
while IFS= read -r d; do
    [ -n "$d" ] && SCONS_DEFS+=("$d")
done < <(python3 - "$DRV" <<'PYEOF'
import ast
import glob
import os
import re
import sys

drv = sys.argv[1]
files = sorted(glob.glob(os.path.join(drv, 'build', '*.scons')))
defs = []
seen = set()

def add(flag):
    flag = flag.strip()
    if not flag:
        return
    if not flag.startswith('-D'):
        flag = '-D' + flag.lstrip('-')
    if flag not in seen:
        seen.add(flag)
        defs.append(flag)

def strings(node):
    if isinstance(node, ast.Constant) and isinstance(node.value, str):
        yield node.value
    elif isinstance(node, (ast.List, ast.Tuple, ast.Set)):
        for elt in node.elts:
            yield from strings(elt)

def positive_env_check(test):
    if isinstance(test, ast.Compare) and len(test.ops) == 1 and isinstance(test.ops[0], ast.In):
        comp = test.comparators[0]
        is_env = isinstance(comp, ast.Name) and comp.id == 'env'
        return isinstance(test.left, ast.Constant) and is_env
    if isinstance(test, ast.BoolOp) and isinstance(test.op, ast.And):
        return any(positive_env_check(v) for v in test.values)
    return False

def walk(node, skip_cpp=False):
    if isinstance(node, ast.If):
        child_skip = skip_cpp or positive_env_check(node.test)
        for n in node.body:
            walk(n, child_skip)
        for n in node.orelse:
            walk(n, skip_cpp)
        return
    if isinstance(node, ast.Assign):
        for t in node.targets:
            name = t.id if isinstance(t, ast.Name) else (t.attr if isinstance(t, ast.Attribute) else None)
            if name == 'CPPDEFINES' and not skip_cpp:
                for s in strings(node.value):
                    add(s)
    elif isinstance(node, ast.Call):
        for kw in node.keywords:
            if kw.arg == 'cflags':
                for s in strings(kw.value):
                    s = s.strip()
                    if s.startswith('-D'):
                        add(s)
            elif kw.arg == 'CPPDEFINES' and not skip_cpp:
                for s in strings(kw.value):
                    add(s)
    for child in ast.iter_child_nodes(node):
        walk(child, skip_cpp)

for path in files:
    try:
        with open(path, encoding='utf-8', errors='replace') as f:
            tree = ast.parse(f.read(), filename=path)
        walk(tree)
    except SyntaxError:
        with open(path, encoding='utf-8', errors='replace') as f:
            text = re.sub(r'#.*', '', f.read())
        for m in re.finditer(r'"-D[A-Za-z_][A-Za-z0-9_]*(?:=[^"]*)?"', text):
            add(m.group(0)[1:-1])

if not files:
    print('warning: no build/*.scons found - no scons macros applied', file=sys.stderr)
elif not defs:
    print('warning: no -D macros extracted from build/*.scons', file=sys.stderr)
for d in defs:
    print(d)
PYEOF
)

echo "tree:   $TREE ($LAYOUT)"
echo "driver: $DRV"
echo "scons defines: ${SCONS_DEFS[*]:-(none)}"
echo

cd "$DRV" || exit 2

# --- what to check ------------------------------------------------------------------------
# The driver dir itself when it holds .c sources, plus the well-known subdirectories of a
# SEE driver package: hexagon/ (C sources), pb/ (protos), registry/ (JSON configuration).
DIRS=("$DRV")
for sub in hexagon pb registry; do
    [ -d "$DRV/$sub" ] && DIRS+=("$DRV/$sub")
done

# extra .c arguments are relative to the driver dir
EXTRA_C=()
if [ "$#" -gt 1 ]; then
    shift 1
    for f in "$@"; do [ -f "$f" ] && EXTRA_C+=("$f"); done
fi

GOOD=0
BAD=0

run_clang() {  # $1 = dir, remaining args = .c files relative to that dir
    local dir=$1 f base out label
    shift
    for f in "$@"; do
        base=$(basename "$f" .c)
        # shellcheck disable=SC2086

        out=$(cd "$dir" && clang "${BASE[@]}" "${SCONS_DEFS[@]}" -I. "${INC[@]}" "${DRV_INC[@]}" -D__FILENAME__="\"$base.c\"" ${EXTRA_DEFS:-} "$f" 2>&1)
        label="OK"
        if echo "$out" | grep -q "error:"; then
            # OpenSSC 8 baselines lack SNS_STD_SENSOR_ATTRID_SERIAL_NUM; the driver can opt out.
            if echo "$out" | grep -q "SNS_STD_SENSOR_ATTRID_SERIAL_NUM"; then
                # shellcheck disable=SC2086

                out=$(cd "$dir" && clang "${BASE[@]}" "${SCONS_DEFS[@]}" -I. "${INC[@]}" "${DRV_INC[@]}" -DTSL2542_DISABLE_PUBLISH_ATTRID_SERIAL_NUM \
                          -D__FILENAME__="\"$base.c\"" ${EXTRA_DEFS:-} "$f" 2>&1)
                label="OK (opt-out: TSL2542_DISABLE_PUBLISH_ATTRID_SERIAL_NUM)"
            fi
        fi
        if echo "$out" | grep -q "error:"; then
            BAD=$((BAD + 1))
            printf '%-46s FAIL\n' "$f"
            echo "$out" | grep "error:" | head -5 | sed 's/^/    /'
        else
            GOOD=$((GOOD + 1))
            printf '%-46s %s\n' "$f" "$label"
        fi
    done
}

# include paths for protoc syntax checks of driver protos (tree protos + nanopb.proto)
PROTO_INC=()
while IFS= read -r d; do PROTO_INC+=(-I"$d"); done <<EOF
$(find "$TREE" -name '*.proto' -exec dirname {} \; | sort -u)
EOF
[ -n "${TSL_NANOPB_GEN:-}" ] && PROTO_INC+=(-I"$TSL_NANOPB_GEN/proto")

for dir in "${DIRS[@]}"; do
    CFILES=()
    for f in "$dir"/*.c; do [ -f "$f" ] && CFILES+=("$(basename "$f")"); done
    if [ "$dir" = "$DRV" ] && [ "${#EXTRA_C[@]}" -gt 0 ]; then
        CFILES+=("${EXTRA_C[@]}")
    fi
    [ "${#CFILES[@]}" -gt 0 ] && run_clang "$dir" "${CFILES[@]}"

    for f in "$dir"/*.proto; do
        [ -f "$f" ] || continue
        base=$(basename "$f")
        if out=$(protoc --descriptor_set_out=/dev/null "${PROTO_INC[@]}" -I"$dir" "$f" 2>&1); then
            GOOD=$((GOOD + 1))
            printf '%-46s OK\n' "$base"
        else
            BAD=$((BAD + 1))
            printf '%-46s FAIL\n' "$base"
            echo "$out" | head -5 | sed 's/^/    /'
        fi
    done

    for f in "$dir"/*.json; do
        [ -f "$f" ] || continue
        base=$(basename "$f")
        if command -v jq >/dev/null 2>&1; then
            if jq . "$f" >/dev/null 2>&1; then
                GOOD=$((GOOD + 1))
                printf '%-46s OK\n' "$base"
            else
                BAD=$((BAD + 1))
                printf '%-46s FAIL\n' "$base"
                jq . "$f" 2>&1 >/dev/null | head -3 | sed 's/^/    /'
            fi
        else
            printf '%-46s SKIP (jq not found)\n' "$base"
        fi
    done
done

echo
TOTAL=$((GOOD + BAD))
if [ "$BAD" -eq 0 ]; then
    echo "result: $TOTAL file(s) checked, all passed"
else
    echo "result: $TOTAL file(s) checked, $BAD failed, $GOOD passed"
fi
[ "$BAD" -eq 0 ]
