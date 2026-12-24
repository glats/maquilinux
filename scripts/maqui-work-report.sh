#!/usr/bin/env bash
set -euo pipefail

ROOT="${1:-$HOME}"

if [[ ! -d "$ROOT" ]]; then
    printf 'maqui-work-report: not a directory: %s\n' "$ROOT" >&2
    exit 2
fi

keep_name() {
    case "$1" in
        maqui-sign-staging|maqui-console-candidate.Jecj206V|.gnupg-maqui-*|RPM-GPG-KEY-maquilinux) return 0 ;;
        *) return 1 ;;
    esac
}

is_legacy() {
    case "$1" in
        maqui-sign-*|kr-*|maqui-console-candidate.*) return 0 ;;
        *) return 1 ;;
    esac
}

size_of() {
    du -sh -- "$1" 2>/dev/null | cut -f1
}

mtime_of() {
    stat -c '%y' -- "$1" 2>/dev/null | cut -d. -f1
}

printf 'Legacy maqui directories under %s\n\n' "$ROOT"

found=0
while IFS= read -r -d '' entry; do
    name="$(basename -- "$entry")"
    if keep_name "$name"; then
        printf '[KEEP] %s (%s, %s)\n' "$entry" "$(size_of "$entry")" "$(mtime_of "$entry")"
    elif is_legacy "$name"; then
        printf '[RM]   %s (%s, %s)\n' "$entry" "$(size_of "$entry")" "$(mtime_of "$entry")"
        printf '       rm -rf -- %q\n' "$entry"
        found=$((found + 1))
    fi
done < <(find "$ROOT" -mindepth 1 -maxdepth 1 \
    \( -name 'maqui-sign-*' -o -name 'maqui-sign-staging.*' -o -name 'kr-*' \
       -o -name 'maqui-sign-compat.*' -o -name 'maqui-console-candidate.*' \
       -o -name '.gnupg-maqui-*' -o -name 'RPM-GPG-KEY-maquilinux' \) -print0 | sort -z)

if ((found == 0)); then
    printf 'No removable legacy directories found.\n'
else
    printf '\n%d removable legacy directories. Nothing was deleted; review and run the commands above.\n' "$found"
fi