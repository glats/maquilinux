#!/usr/bin/env bash

source "$MQL_PROJECT_ROOT/lib/common.sh"

base_snapshot_manifest_write() {
    local tree="$1" target="$2" temporary="$2.tmp"
    if [[ "${MQL_SNAPSHOT_NO_ELEVATE:-0}" == 1 || "$(id -u)" == 0 ]]; then
        base_snapshot_manifest write "$tree" > "$temporary" || return 1
        mv -f -- "$temporary" "$target"
        return $?
    fi
    sudo -n env "MQL_PROJECT_ROOT=${MQL_PROJECT_ROOT:-$(dirname -- "${BASH_SOURCE[0]}")/..}" \
        bash -c '
        set -euo pipefail
        source "$1"
        base_snapshot_manifest write "$2" > "$3"
    ' _ "${BASH_SOURCE[0]}" "$tree" "$temporary" || return 1
    sudo -n mv -f -- "$temporary" "$target"
}

base_snapshot_manifest() {
    python3 -I - "$@" <<'PY'
import hashlib
import json
import os
import stat
import sys

TYPES = {
    stat.S_IFDIR: "directory",
    stat.S_IFREG: "file",
    stat.S_IFLNK: "symlink",
    stat.S_IFCHR: "character-device",
    stat.S_IFBLK: "block-device",
    stat.S_IFIFO: "fifo",
    stat.S_IFSOCK: "socket",
}


def xattr_digest(path):
    digest = hashlib.sha256()
    for name in sorted(os.listxattr(path, follow_symlinks=False), key=os.fsencode):
        value = os.getxattr(path, name, follow_symlinks=False)
        digest.update(os.fsencode(name) + b"\0")
        digest.update(len(value).to_bytes(8, "big"))
        digest.update(value)
    return digest.hexdigest()


def file_digest(path):
    digest = hashlib.sha256()
    with open(path, "rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def entries(root):
    hardlinks = {}

    def walk(path, relative):
        info = os.lstat(path)
        kind = TYPES[stat.S_IFMT(info.st_mode)]
        inode = (info.st_dev, info.st_ino)
        linked = kind != "directory" and info.st_nlink > 1
        if linked and inode in hardlinks:
            yield dict(hardlinks[inode], path=relative)
            return

        entry = dict(path=relative, type=kind, mode=f"{stat.S_IMODE(info.st_mode):04o}",
                     uid=info.st_uid, gid=info.st_gid, xattrs=xattr_digest(path))
        if kind != "directory":
            entry["hardlink"] = relative
        if kind == "file":
            entry["sha256"] = file_digest(path)
        elif kind == "symlink":
            entry["target"] = os.readlink(path)
        elif kind in ("character-device", "block-device"):
            entry.update(major=os.major(info.st_rdev), minor=os.minor(info.st_rdev))
        if linked:
            hardlinks[inode] = entry
        yield entry

        if kind == "directory":
            for child in sorted(os.listdir(path)):
                child_relative = child if relative == "." else relative + "/" + child
                yield from walk(os.path.join(path, child), child_relative)

    yield from walk(root, ".")


def path_key(path):
    return () if path == "." else tuple(path.split("/"))


def verify(root, manifest):
    actual = iter(entries(root))
    with open(manifest, encoding="utf-8") as recorded:
        for line in recorded:
            expected = json.loads(line)
            if not isinstance(expected, dict) or not isinstance(expected.get("path"), str):
                raise ValueError("Invalid manifest entry: missing path")
            path = expected["path"]
            current = next(actual, None)
            if current is None or path_key(path) < path_key(current["path"]):
                raise ValueError(f"Missing snapshot entry: {path!r}")
            if path != current["path"]:
                raise ValueError(f"Extra snapshot entry: {current['path']!r}")
            for key, value in current.items():
                recorded_value = expected.get(key)
                if type(value) is not type(recorded_value) or value != recorded_value:
                    raise ValueError(f"{key} mismatch for snapshot entry: {path!r}")
            if current.keys() != expected.keys():
                raise ValueError(f"Unknown manifest field for snapshot entry: {path!r}")
        current = next(actual, None)
        if current is not None:
            raise ValueError(f"Extra snapshot entry: {current['path']!r}")


try:
    action, root, *args = sys.argv[1:]
    if action == "write":
        for entry in entries(root):
            print(json.dumps(entry, separators=(",", ":")))
    else:
        verify(root, args[0])
except (OSError, ValueError) as error:
    print(f"Snapshot manifest check failed: {error}", file=sys.stderr)
    sys.exit(1)
PY
}

base_snapshot_verify_tree() {
    local snapshot="$1" manifest="$1/manifest.jsonl" tree
    if [[ -d "$snapshot/base" && ! -L "$snapshot/base" && ! -e "$snapshot/upper" && ! -L "$snapshot/upper" ]]; then
        tree="$snapshot/base"
    elif [[ -d "$snapshot/upper" && ! -L "$snapshot/upper" && ! -e "$snapshot/base" && ! -L "$snapshot/base" ]]; then
        tree="$snapshot/upper"
    else
        log_error "Snapshot holds no single tree: $snapshot"
        return 1
    fi
    if [[ ! -f "$manifest" || -L "$manifest" ]]; then
        log_error "Missing snapshot manifest: $manifest"
        return 1
    fi
    if [[ "${MQL_SNAPSHOT_NO_ELEVATE:-0}" == 1 || "$(id -u)" == 0 ]]; then
        base_snapshot_manifest verify "$tree" "$manifest"
        return $?
    fi
    sudo -n env "MQL_PROJECT_ROOT=${MQL_PROJECT_ROOT:-$(dirname -- "${BASH_SOURCE[0]}")/..}" \
        bash -c '
        set -euo pipefail
        source "$1"
        base_snapshot_manifest verify "$2" "$3"
    ' _ "${BASH_SOURCE[0]}" "$tree" "$manifest"
}

base_snapshot_elevated() {
    if [[ "${MQL_SNAPSHOT_NO_ELEVATE:-0}" == 1 ]]; then
        "$@"
        return $?
    fi
    if [[ "$(id -u)" == 0 ]]; then
        "$@"
        return $?
    fi
    sudo -n "$@"
}

base_snapshot_reflink_supported() {
    local directory="$1" probe source
    probe="$(mktemp -d -- "$directory/.reflink-probe.XXXXXX" 2>/dev/null)" || return 1
    source="$probe/source"
    if ! printf 'probe\n' >"$source" 2>/dev/null; then
        rm -rf -- "$probe"
        return 1
    fi
    if cp -a --reflink=always -- "$source" "$probe/copy" 2>/dev/null; then
        rm -rf -- "$probe"
        return 0
    fi
    rm -rf -- "$probe"
    return 1
}

base_snapshot_copy_mode() {
    local directory="$1" choice="${MQL_SNAPSHOT_REFLINK:-auto}"
    case "$choice" in
        always)
            printf '%s\n' '--reflink=always'
            return 0
            ;;
        never)
            printf '%s\n' '--reflink=never'
            return 0
            ;;
    esac
    if base_snapshot_reflink_supported "$directory"; then
        printf '%s\n' '--reflink=always'
        return 0
    fi
    log_info "Reflink is unsupported on this filesystem; snapshotting with a plain copy"
    printf '%s\n' '--reflink=never'
}

base_snapshot_tree_bytes() {
    local tree="$1" value
    value="$(du -s --block-size=1 -- "$tree" 2>/dev/null | cut -f1)" || return 1
    [[ "$value" =~ ^[0-9]+$ ]] || return 1
    printf '%s\n' "$value"
}

base_snapshot_free_bytes() {
    local directory="$1" value
    value="$(df -P -B1 -- "$directory" 2>/dev/null | awk 'NR == 2 { print $4 }')" || return 1
    [[ "$value" =~ ^[0-9]+$ ]] || return 1
    printf '%s\n' "$value"
}

base_snapshot_dir() {
    if [[ -z "${MQL_SNAPSHOT_DIR:-}" ]]; then
        log_error "MQL_SNAPSHOT_DIR is not set; configure it in mql.local"
        return 1
    fi
    if [[ ! -d "$MQL_SNAPSHOT_DIR" ]]; then
        log_error "Snapshot directory does not exist: $MQL_SNAPSHOT_DIR"
        return 1
    fi
    realpath -e -- "$MQL_SNAPSHOT_DIR"
}

base_snapshot_valid_name() {
    [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._+-]*$ && "$1" != *.partial ]]
}

base_snapshot_verify() {
    local name="${1:-}" directory
    if [[ $# -ne 1 ]] || ! base_snapshot_valid_name "$name"; then
        log_error "Usage: mql backup snapshot verify <name>"
        return 1
    fi
    directory="$(base_snapshot_dir)" || return 1
    if [[ -L "$directory/$name" ]]; then
        log_error "Snapshot name points to a symlink: $name"
        return 1
    fi
    base_snapshot_verify_tree "$directory/$name" || return 1
    log_ok "Snapshot verified: $name"
}

base_snapshot_create_tree() {
    local tag="$1" kind="$2" directory tree tree_device snapshot_device
    if [[ $# -ne 2 ]] || ! base_snapshot_valid_name "$tag"; then
        log_error "Usage: mql backup snapshot {create <tag>|create-upper <tag>}"
        return 1
    fi
    tree="$(get_rootfs_path)" || return 1
    case "$kind" in
        base) tree="$tree/base" ;;
        upper) tree="$tree/layers/upper" ;;
        *) return 1 ;;
    esac
    directory="$(base_snapshot_dir)" || return 1
    if [[ ! -d "$tree" ]]; then
        log_error "Snapshot source directory not found: $tree"
        return 1
    fi
    tree="$(realpath -e -- "$tree")" || return 1
    if [[ "$directory" == "$tree" || "$directory" == "${tree%/}/"* ]]; then
        log_error "Snapshot directory must be outside the $kind tree"
        return 1
    fi
    tree_device="$(stat -c %d -- "$tree")" || return 1
    snapshot_device="$(stat -c %d -- "$directory")" || return 1
    if [[ "$tree_device" != "$snapshot_device" ]]; then
        log_error "Snapshot directory must be on the same filesystem as the $kind tree"
        return 1
    fi

    local timestamp snapshot partial
    timestamp="$(date +%Y%m%d-%H%M%S-%N)" || return 1
    snapshot="$directory/$timestamp-$tag"
    partial="$snapshot.partial"
    if [[ -e "$snapshot" || -L "$snapshot" || -e "$partial" || -L "$partial" ]]; then
        log_error "Snapshot already exists: $snapshot (or its .partial directory)"
        return 1
    fi
    local copy_mode tree_bytes free_bytes required
    copy_mode="$(base_snapshot_copy_mode "$directory")" || return 1
    tree_bytes="$(base_snapshot_tree_bytes "$tree")" || return 1
    free_bytes="$(base_snapshot_free_bytes "$directory")" || return 1
    required=$((tree_bytes + (64 * 1024 * 1024)))
    if ((free_bytes < required)); then
        log_error "Not enough space for a $kind snapshot: need $((required / 1048576)) MiB, have $((free_bytes / 1048576)) MiB in $directory"
        return 1
    fi
    base_snapshot_elevated mkdir -- "$partial" || return 1
    if ! base_snapshot_elevated cp -a "$copy_mode" -- "$tree" "$partial/$kind"; then
        base_snapshot_elevated rm -rf -- "$partial/$kind" || true
        log_error "Snapshot copy failed; incomplete snapshot retained: $partial"
        return 1
    fi
    local manifest="$partial/manifest.jsonl"
    if ! base_snapshot_manifest_write "$tree" "$manifest"; then
        base_snapshot_elevated rm -rf -- "$partial" || true
        log_error "Could not write the snapshot manifest for: $tree"
        return 1
    fi
    base_snapshot_verify_tree "$partial" || return 1

    if ! mv -T -n -- "$partial" "$snapshot" || [[ -e "$partial" ]]; then
        log_error "Could not finalize snapshot; incomplete snapshot retained: $partial"
        return 1
    fi
    log_ok "Snapshot created and verified: $snapshot"
}

base_snapshot_create() {
    base_snapshot_create_tree "${1:-}" base "${@:2}"
}

mql_base_snapshot() {
    local subcmd="${1:-}"
    shift || true
    case "$subcmd" in
        create) base_snapshot_create "$@" ;;
        create-upper) base_snapshot_create_tree "${1:-}" upper "${@:2}" ;;
        verify) base_snapshot_verify "$@" ;;
        *) log_error "Usage: mql backup snapshot {create <tag>|create-upper <tag>|verify <name>}"; return 1 ;;
    esac
}
