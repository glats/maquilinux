# shellcheck shell=bash
MAQUI_WORK_DIR="${MAQUI_WORK_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/maqui}"
mkdir -p "$MAQUI_WORK_DIR/sign" "$MAQUI_WORK_DIR/keyrings" "$MAQUI_WORK_DIR/candidates"
chmod 700 "$MAQUI_WORK_DIR" 2>/dev/null || true

MAQUI_TEMP_DIRS=()
MAQUI_LAST_TEMP_DIR=""
export MAQUI_LAST_TEMP_DIR

maqui_temp_dir() {
    local purpose="$1" pattern="${2:-XXXXXXXX}" dir
    dir="$(mktemp -d "$MAQUI_WORK_DIR/$purpose/$pattern")" || return 1
    MAQUI_TEMP_DIRS+=("$dir")
    MAQUI_LAST_TEMP_DIR="$dir"
}

maqui_cleanup() {
    [[ "${MAQUI_KEEP_WORK:-0}" == "1" ]] && return 0
    local dir real base
    base="$(realpath -- "$MAQUI_WORK_DIR" 2>/dev/null)" || base="$MAQUI_WORK_DIR"
    for dir in "${MAQUI_TEMP_DIRS[@]:-}"; do
        [[ -n "$dir" ]] || continue
        [[ -d "$dir" ]] || continue
        real="$(realpath -- "$dir" 2>/dev/null)" || continue
        case "$real" in
            "$base"/*)
                rm -rf -- "$real"
                ;;
        esac
    done
}