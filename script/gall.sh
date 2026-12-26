#!/bin/bash
set -Eeuo pipefail
##########################################################################
# Usage:
# ./gall.sh [OPTIONS] [output_zip_name]
#
# Options:
#   -p PASSWORD               Set password for zip encryption. No password if omitted.
#   -u, --include-untracked    Include untracked new files.
#                              Default behavior: ONLY package tracked modified files.
#   -l, --last-commit-diff     Save the diff of the last commit (HEAD~1..HEAD)
#                              instead of uncommitted changes; package files
#                              changed in that commit.
#   -c COMMIT, --commit COMMIT Save the diff of the specified commit
#                              (<commit>^..<commit>) instead of uncommitted
#                              changes; package files changed in that commit.
#                              <COMMIT> accepts any git rev: full/short hash,
#                              HEAD, tag, branch... Mutually exclusive with -l.
#   -h, --help                 Show help message
#
# Examples:
# 1) Encrypted, only tracked files(default), auto name
# ./gall.sh -p Test@123
#
# 2) Include untracked files, custom archive name, no encryption
# ./gall.sh -u patch_2026.zip
#
# 3) Encrypted + include untracked files, custom name
# ./gall.sh -p abc123 -u mypatch.zip
#
# 4) Save the last commit's diff, custom name
# ./gall.sh -l last_commit.zip
#
# 5) Save the diff of a specific commit, custom name
# ./gall.sh -c a1b2c3d commit_diff.zip
##########################################################################
# Initialize variables
ZIP_PWD=""
INCLUDE_UNTRACKED=false
LAST_COMMIT_DIFF=false
DIFF_COMMIT=""
OUT_ZIP=""
ZIP_ARGS=()
cleanup() {
    if [[ -n "${TMP_DIR:-}" && -d "${TMP_DIR}" ]]; then
        rm -rf "${TMP_DIR}"
    fi
}
trap cleanup SIGINT SIGTERM ERR EXIT
show_help() {
    awk 'f && /^#[#]{5,}/ {exit} /^# Usage:/ {f=1} f {sub(/^# ?/,""); print}' "$0"
    exit 0
}
# Cross-platform sed in-place helper
sed_inplace() {
    local expr="$1"
    local file="$2"
    if [[ "$(uname -s)" == "Darwin" ]]; then
        sed -i '' "${expr}" "${file}"
    else
        sed -i "${expr}" "${file}"
    fi
}
# Parse command arguments
while [[ $# -gt 0 ]]; do
    arg="$1"
    case "${arg}" in
        -p)
            if [[ -z "$2" ]]; then
                echo "Error: -p requires password argument"
                exit 1
            fi
            ZIP_PWD="$2"
            shift 2
            ;;
        -u|--include-untracked)
            INCLUDE_UNTRACKED=true
            shift
            ;;
        -l|--last-commit-diff)
            LAST_COMMIT_DIFF=true
            shift
            ;;
        -c|--commit)
            if [[ -z "${2:-}" ]]; then
                echo "Error: -c requires commit hash argument"
                exit 1
            fi
            DIFF_COMMIT="$2"
            shift 2
            ;;
        -h|--help)
            show_help
            ;;
        *)
            if [[ -z "${OUT_ZIP}" ]]; then
                OUT_ZIP="${arg}"
            fi
            shift
            ;;
    esac
done
# -l and -c are mutually exclusive
if ${LAST_COMMIT_DIFF} && [[ -n "${DIFF_COMMIT}" ]]; then
    echo "Error: -l and -c cannot be used together"
    exit 1
fi
# Check required commands
command -v git >/dev/null 2>&1 || { echo "Error: git is not installed"; exit 1; }
command -v zip >/dev/null 2>&1 || { echo "Error: zip utility is not installed"; exit 1; }
# Generate default zip filename if not specified
if [[ -z "${OUT_ZIP}" ]]; then
    TS=$(date +%Y%m%d_%H%M%S)
    OUT_ZIP="git_mod_${TS}.zip"
fi
# Force git output in English to avoid parsing issues
export LC_ALL=C
# Temporary workspace
TMP_DIR=$(mktemp -d /tmp/gitpack.XXXXXX)
FILE_LIST="${TMP_DIR}/filelist.txt"
DIFF_FILE="${TMP_DIR}/changes.patch"
# Remove old archive if exists
[[ -f "${OUT_ZIP}" ]] && rm -f "${OUT_ZIP}"
# Determine diff range: specific commit, last commit, or uncommitted changes
DIFF_ARGS=()
if [[ -n "${DIFF_COMMIT}" ]]; then
    git rev-parse --git-dir >/dev/null 2>&1 || { echo "Error: not inside a git repository"; exit 1; }
    COMMIT_SHA=$(git rev-parse --verify -q "${DIFF_COMMIT}^{commit}" || true)
    if [[ -z "${COMMIT_SHA}" ]]; then
        echo "Error: commit '${DIFF_COMMIT}' not found in this repository."
        exit 1
    fi
    if git rev-parse --verify -q "${COMMIT_SHA}^" >/dev/null 2>&1; then
        DIFF_ARGS=("${COMMIT_SHA}^" "${COMMIT_SHA}")
    else
        # Root commit: diff against the empty tree
        EMPTY_TREE=$(git hash-object -t tree /dev/null)
        DIFF_ARGS=("${EMPTY_TREE}" "${COMMIT_SHA}")
        echo ">>> Note: root commit, diffing against empty tree"
    fi
    echo ">>> Diff source: commit ${COMMIT_SHA} (${COMMIT_SHA:0:8})"
    git show -s --format='>>> Subject: %s' "${COMMIT_SHA}"
elif ${LAST_COMMIT_DIFF}; then
    if ! git rev-parse --verify -q HEAD~1 >/dev/null 2>&1; then
        echo "Error: no previous commit (HEAD~1) exists, cannot diff the last commit."
        exit 1
    fi
    DIFF_ARGS=(HEAD~1 HEAD)
    echo ">>> Diff source: last commit (HEAD~1..HEAD)"
else
    DIFF_ARGS=(HEAD)
    echo ">>> Diff source: uncommitted changes (working tree vs HEAD)"
fi
git diff "${DIFF_ARGS[@]}" > "${DIFF_FILE}"
# Collect target file list
: > "${FILE_LIST}"
git diff --name-only "${DIFF_ARGS[@]}" >> "${FILE_LIST}"
if ${INCLUDE_UNTRACKED}; then
    echo ">>> Mode: tracked modified files + untracked new files"
    git ls-files --others --exclude-standard >> "${FILE_LIST}"
else
    echo ">>> Mode: ONLY tracked modified files (default)"
fi
# Remove duplicate entries & filter empty lines
sort -u "${FILE_LIST}" -o "${FILE_LIST}"
sed_inplace '/^$/d' "${FILE_LIST}"
# Check if no changed files
if [[ ! -s "${FILE_LIST}" ]]; then
    echo "No modified files detected, exit without creating archive."
    exit 0
fi
echo "==================== File List To Package ===================="
cat "${FILE_LIST}"
echo "=============================================================="
# Build zip command arguments
if [[ -n "${ZIP_PWD}" ]]; then
    ZIP_ARGS+=("-P" "${ZIP_PWD}")
    echo ">>> Zip encryption enabled"
fi
# Add changes.patch directly into ZIP root ( -j discard directory path )
zip ${ZIP_ARGS[@]+"${ZIP_ARGS[@]}"} -q -j "${OUT_ZIP}" "${DIFF_FILE}"
# Add source files, support paths with spaces
while IFS= read -r fname; do
    [[ -z "${fname}" ]] && continue
    if [[ -f "${fname}" || -d "${fname}" ]]; then
        zip ${ZIP_ARGS[@]+"${ZIP_ARGS[@]}"} -q "${OUT_ZIP}" "${fname}"
    fi
done < "${FILE_LIST}"
echo -e "\n✅ Packaging completed: ${OUT_ZIP}"
if [[ -n "${ZIP_PWD}" ]]; then
    echo "🔒 Archive password: ${ZIP_PWD}"
fi
