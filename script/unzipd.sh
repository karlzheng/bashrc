#!/usr/bin/env bash
##########################################################################
# unzipd - Extract <name>.zip into a directory named <name>/ (tar-like),
#          keeping the timestamps stored inside the archive.
#
# Usage:
#   unzipd [OPTIONS] archive.zip [target_dir]
#
# Options:
#   -q              Quiet mode (no per-file listing).
#   -n              Never overwrite existing files.
#                   Default: overwrite silently, same as `tar xmf`.
#   -p PASSWORD     Password for encrypted archives (same as gall.sh -p).
#   -h              Show this help.
#
# Behavior:
#   - Target dir defaults to the archive path with the .zip suffix removed,
#     created next to the archive (unzip -d creates it when missing).
#   - Files and directories come out with the mtime stored in the zip,
#     because unzip restores the archive timestamps by default - no extra
#     touch step needed.
#
# Examples:
#   unzipd git_mod_20261126_121225.zip        # -> ./git_mod_20261126_121225/
#   unzipd -q -p Test@123 patch.zip           # encrypted, quiet
#   unzipd a.zip /tmp/out                     # explicit target dir
##########################################################################

unzipd() {
    local opt password="" quiet=0 overwrite=1
    local archive="" target=""

    OPTIND=1
    while getopts ":qnp:h" opt; do
        case "${opt}" in
            q) quiet=1 ;;
            n) overwrite=0 ;;
            p) password="${OPTARG}" ;;
            h) unzipd_help; return 0 ;;
            :)
                echo "Error: -${OPTARG} requires an argument" >&2
                return 1
                ;;
            \?)
                echo "Error: invalid option -${OPTARG}" >&2
                return 1
                ;;
        esac
    done
    shift $((OPTIND - 1))

    archive="${1:-}"
    target="${2:-}"

    if [[ -z "${archive}" ]]; then
        echo "Error: no archive specified" >&2
        unzipd_help >&2
        return 1
    fi
    if [[ ! -f "${archive}" ]]; then
        echo "Error: '${archive}' not found" >&2
        return 1
    fi
    command -v unzip >/dev/null 2>&1 || { echo "Error: unzip is not installed" >&2; return 1; }

    # Derive target dir from archive name when not given explicitly
    if [[ -z "${target}" ]]; then
        local base="${archive##*/}"
        case "${base}" in
            *.zip|*.ZIP|*.Zip|*.zIP) base="${base%.*}" ;;
        esac
        if [[ "${archive}" == */* ]]; then
            target="${archive%/*}/${base}"
        else
            target="${base}"
        fi
    fi

    # Build unzip arguments
    local -a UZ_ARGS=()
    if [[ ${quiet} -eq 1 ]]; then
        UZ_ARGS+=("-q")
    fi
    if [[ ${overwrite} -eq 1 ]]; then
        UZ_ARGS+=("-o")
    fi
    if [[ -n "${password}" ]]; then
        UZ_ARGS+=("-P" "${password}")
    fi

    echo ">>> Extracting: ${archive} -> ${target}/"
    # unzip -d creates the target directory and restores stored timestamps
    if ! unzip ${UZ_ARGS[@]+"${UZ_ARGS[@]}"} "${archive}" -d "${target}"; then
        echo "Error: extraction failed (wrong password or corrupt archive?)" >&2
        return 1
    fi

    echo -e "\n✅ Extracted to: ${target}/"
    return 0
}

unzipd_help() {
    awk 'f && /^#[#]{5,}/ {exit} /^# unzipd/ {f=1} f {sub(/^# ?/,""); print}' "${BASH_SOURCE[0]}"
}

# Allow direct execution: ./unzipd.sh archive.zip
if [[ "${BASH_SOURCE[0]:-}" == "${0}" ]]; then
    unzipd "$@"
fi
