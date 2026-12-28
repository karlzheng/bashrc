#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

while IFS= read -r -d '' file; do
    target="${file%.txt}"
    if [[ -e "$target" ]]; then
        echo "跳过（目标已存在）: $file" >&2
    else
        mv "$file" "$target"
        echo "已重命名: $file -> $target"
    fi
done < <(find "$ROOT_DIR" -type f -name '*.txt' -print0)
