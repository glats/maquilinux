#!/usr/bin/env bash
# Server-side script: Update index.json for download.maquilinux.org
# This runs on the web server, not the developer machine

set -euo pipefail

BASE_DIR="${1:-/var/www/maquiroot}"
INDEX_FILE="$BASE_DIR/index.json"

[[ -d "$BASE_DIR" ]] || exit 1
cd "$BASE_DIR" || exit 1

entries_file="$(mktemp "$BASE_DIR/.index.json.entries.XXXXXX")"
index_tmp="$(mktemp "$BASE_DIR/.index.json.tmp.XXXXXX")"
trap 'rm -f "$entries_file" "$index_tmp"' EXIT

collect() {
    local dir="$1" type="$2" suffix="$3" file
    [[ -d "$dir" && ! -L "$dir" ]] || return 0
    for file in "$dir"/*"$suffix"; do
        [[ -f "$file" && ! -L "$file" ]] || continue
        printf '%s\t%s\n' "${file#./}" "$type" >> "$entries_file"
    done
}

collect latest latest .tar.gz
collect latest latest .tar.xz
collect history history .tar.gz
collect history history .tar.xz
collect iso/latest latest .iso
collect iso/history history .iso

[[ -s "$entries_file" ]] || exit 1
sort -u "$entries_file" -o "$entries_file"

jq -R -s '
    split("\n")
    | map(select(length > 0) | split("\t") | {file: .[0], type: .[1]})
' "$entries_file" > "$index_tmp"

jq -e 'type == "array" and all(.[]; has("file") and has("type"))' "$index_tmp" > /dev/null
mv "$index_tmp" "$INDEX_FILE"
trap - EXIT
rm -f "$entries_file"

echo "Index updated: $INDEX_FILE"
