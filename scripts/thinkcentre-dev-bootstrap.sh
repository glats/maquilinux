#!/usr/bin/env bash
set -euo pipefail

SELF="$(readlink -f -- "${BASH_SOURCE[0]}")"
PROJECT_ROOT="$(cd -- "$(dirname -- "$SELF")/.." && pwd)"

SESSION_ROOT="${MQL_SESSION_ROOT:-$HOME/maqui-unify-builder-28ba563}"
EXT_MNT="${MQL_EXT_MNT:-/run/media/glats/maquilinux}"
PRIVATE_DIR="${MQL_PRIVATE_DIR:-$SESSION_ROOT/evidence/private-mate-ohswI2}"
WORK_DIR="${MQL_WORK_DIR:-$EXT_MNT/dev-private-mate}"
CHECKOUT_DIR="${MQL_CHECKOUT:-$PRIVATE_DIR/checkout}"
LOCK_FILE="${MQL_LOCK_FILE:-$SESSION_ROOT/chain.lock}"
CERT_FILE="${MQL_CERT_FILE:-$PRIVATE_DIR/repo/SOURCES/RPM-GPG-KEY-maquilinux}"
if [[ -z "${MQL_CERT_FILE:-}" && ! -f "$CERT_FILE" ]]; then
    CERT_FILE="$CHECKOUT_DIR/packages/maquilinux-release/sources/RPM-GPG-KEY-maquilinux"
fi
SEED_DIR="${MQL_SEED_DIR:-$WORK_DIR/rootfs/base}"
ROOTFS_DIR="${MQL_PRIVATE_ROOTFS:-$WORK_DIR/rootfs}"
SNAPSHOT_DIR="${MQL_PRIVATE_SNAPSHOTS:-$WORK_DIR/snapshots}"
REPO_DEST="${MQL_PRIVATE_REPO_DEST:-$WORK_DIR/repo}"
ARCHIVE_DIR="$WORK_DIR/archive"
LOG_DIR="${MQL_BOOTSTRAP_LOG_DIR:-$WORK_DIR/logs}"
ORDER_FILE="${MQL_BOOTSTRAP_ORDER:-$PROJECT_ROOT/scripts/data/mate-bootstrap-order.txt}"

PIN_PKG_LIST_SHA="${MQL_PIN_PKG_LIST_SHA:-f8f1d74c484f12c568a9839e08f88cd915f0409087a6aa8c2cdc821b30469e19}"
PIN_RPMDB_SHA="${MQL_PIN_RPMDB_SHA:-784ebe60d277066d5e47a70e512835598db8dd4977d430179c263a009d738a9a}"
PRIMARY_FP="6CB659CAC733F22436B81DB25C5012D739130755"

KERNEL_VERSION="6.17.9"
KERNEL_TARBALL="linux-${KERNEL_VERSION}.tar.xz"
KERNEL_BASE_URL="https://cdn.kernel.org/pub/linux/kernel/v6.x"
KERNEL_SUMS_URL="${KERNEL_BASE_URL}/sha256sums.asc"

EXT_MIN_FREE=$((40 * 1024 * 1024 * 1024))
ARCHIVE_HEADROOM=$((10 * 1024 * 1024 * 1024))
BUILD_MIN_FREE=$((8 * 1024 * 1024 * 1024))
KEEP_SNAPSHOT_PAIRS=2

SAFE_PHASES=(preflight layout verify-seed archive-copy configure)
VALID_PHASES=(preflight layout verify-seed archive-copy configure build-headers install-signed bootstrap-chain status)

DRY_RUN=1
REQUIRES_QUIET=0
PHASE=""
NEXT=0
RPM_DIR=""
LOG_FILE=""
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"

usage() {
    cat <<'EOF'
Usage: thinkcentre-dev-bootstrap.sh --phase NAME [--apply|--dry-run] [options]

Phases:
  preflight        verify host, mount, space, lock and target paths
  layout           create dev-private-mate directories (never deletes)
  verify-seed      recompute package-list and rpmdb digests of the seed
  archive-copy     copy move candidates to the external disk (originals kept)
  configure        rewrite checkout/mql.local to the private layout
  build-headers    build linux-api-headers under chain.lock and write HANDOFF
  install-signed   verify signed RPMs with native RPM and install into the base
  bootstrap-chain  build the next satisfiable package (--next), then stop
  status           show progress, disk usage and next action
  all-safe         preflight, layout, verify-seed, archive-copy, configure

Options:
  --apply          perform actions (default is a dry run)
  --dry-run        only print what would be done
  --next           bootstrap-chain: build the next satisfiable package
  --rpm-dir DIR    install-signed: directory holding the signed RPMs
  --help           show this help

Environment overrides: MQL_SESSION_ROOT, MQL_EXT_MNT, MQL_PRIVATE_DIR,
MQL_WORK_DIR, MQL_CHECKOUT, MQL_LOCK_FILE, MQL_CERT_FILE, MQL_SEED_DIR,
MQL_PRIVATE_ROOTFS, MQL_PRIVATE_SNAPSHOTS, MQL_PRIVATE_REPO_DEST,
MQL_BOOTSTRAP_LOG_DIR, MQL_BOOTSTRAP_ORDER, MQL_ARCHIVE_CANDIDATES,
MQL_KERNEL_SHA256, MQL_KERNEL_SUMS_FILE.
EOF
}

project_spec_file() {
    local name="$1"
    local package_spec="$PROJECT_ROOT/packages/$name/$name.spec"
    if [[ -f "$package_spec" ]]; then
        printf '%s\n' "$package_spec"
    elif [[ -f "$PROJECT_ROOT/SPECS/$name.spec" ]]; then
        printf '%s\n' "$PROJECT_ROOT/SPECS/$name.spec"
    else
        return 1
    fi
}

die() {
    printf '[ERROR] %s\n' "$*" >&2
    exit 1
}

_log_append() {
    [[ -n "$LOG_FILE" ]] || return 0
    printf '%s\n' "$*" >>"$LOG_FILE" 2>/dev/null || true
}

log_info() {
    printf '[INFO] %s\n' "$*" >&2
    _log_append "[INFO] $*"
}

log_ok() {
    printf '[OK] %s\n' "$*" >&2
    _log_append "[OK] $*"
}

log_warn() {
    printf '[WARN] %s\n' "$*" >&2
    _log_append "[WARN] $*"
}

log_step() {
    printf '=> %s\n' "$*" >&2
    _log_append "=> $*"
}

run() {
    if ((DRY_RUN)); then
        printf 'DRY-RUN:'
        printf ' %q' "$@"
        printf '\n'
        return 0
    fi
    "$@"
}

run_sudo() {
    if ((DRY_RUN)); then
        printf 'DRY-RUN: sudo -n'
        printf ' %q' "$@"
        printf '\n'
        return 0
    fi
    sudo -n "$@"
}

rsync_priv() {
    if ((EUID == 0)); then
        rsync "$@"
        return 0
    fi
    sudo -n rsync "$@"
}

guard_build_space() {
    local free
    free="$(fs_avail "$WORK_DIR")" || free=""
    if [[ ! "$free" =~ ^[0-9]+$ ]]; then
        log_warn "cannot read free space for $WORK_DIR"
        return 1
    fi
    if ((free < BUILD_MIN_FREE)); then
        log_warn "external free space $(human_bytes "$free") is below the $((BUILD_MIN_FREE / 1073741824)) GiB build floor"
        return 1
    fi
    return 0
}

snapshot_dir_safe() {
    local real root
    real="$(realpath -e -- "$SNAPSHOT_DIR" 2>/dev/null)" || return 1
    root="$(realpath -e -- "$WORK_DIR" 2>/dev/null)" || return 1
    [[ "$real" == "$root/snapshots" ]] || return 1
    printf '%s\n' "$real"
}

snapshot_in_use() {
    local path="$1" target
    mountpoint -q "$path" 2>/dev/null && return 0
    target="$(findmnt -rn -o TARGET --target "$path" 2>/dev/null | head -n 1)"
    [[ -n "$target" ]] || return 1
    [[ "$target" == "$path" || "$target" == "$path"/* ]]
}

snapshot_prune_candidates() {
    local dir="$1" entry name
    local -a complete=() partial=() pre=() post=() keep=()
    for entry in "$dir"/*; do
        [[ -e "$entry" || -L "$entry" ]] || continue
        name="$(basename -- "$entry")"
        [[ "$name" =~ ^[0-9]{8}-[0-9]{6}-[0-9]+- ]] || continue
        if [[ "$name" == *.partial ]]; then
            partial+=("$name")
            continue
        fi
        [[ -f "$entry/manifest.jsonl" ]] || continue
        complete+=("$name")
        case "$name" in
            *-pre-*) pre+=("$name") ;;
            *-post-*) post+=("$name") ;;
        esac
    done
    local name_kind list
    for name_kind in pre post; do
        if [[ "$name_kind" == pre ]]; then
            list=("${pre[@]}")
        else
            list=("${post[@]}")
        fi
        ((${#list[@]} > 0)) || continue
        mapfile -t list < <(printf '%s\n' "${list[@]}" | sort -r | head -n "$KEEP_SNAPSHOT_PAIRS")
        keep+=("${list[@]}")
    done
    for name in "${complete[@]}"; do
        case "$name" in
            *-pre-*|*-post-*) ;;
            *) continue ;;
        esac
        local kept=0 candidate
        for candidate in "${keep[@]:-}"; do
            [[ "$candidate" == "$name" ]] && { kept=1; break; }
        done
        ((kept)) && continue
        printf 'complete\t%s\n' "$name"
    done
    for name in "${partial[@]}"; do
        snapshot_in_use "$dir/$name" && continue
        printf 'partial\t%s\n' "$name"
    done
    return 0
}

prune_snapshots() {
    local dir entry kind name path size removed=0 freed=0 log
    dir="$(snapshot_dir_safe)" || {
        log_warn "snapshot directory is not $WORK_DIR/snapshots; skipping prune"
        return 0
    }
    log="$(mktemp "${TMPDIR:-/tmp}/snapshot-prune.XXXXXX")" || log=""
    while IFS=$'\t' read -r kind name; do
        [[ -n "$name" ]] || continue
        path="$dir/$name"
        size="$(du -s --block-size=1 -- "$path" 2>/dev/null | cut -f1)" || size=0
        [[ "$size" =~ ^[0-9]+$ ]] || size=0
        if ((DRY_RUN)); then
            printf 'DRY-RUN: would remove %s snapshot %s (%s)\n' "$kind" "$name" "$(human_bytes "$size")"
            continue
        fi
        if snapshot_in_use "$path"; then
            log_warn "snapshot in use, keeping: $name"
            continue
        fi
        privileged_probe rm -rf -- "$path" || { log_warn "could not remove snapshot: $name"; continue; }
        removed=$((removed + 1))
        freed=$((freed + size))
        [[ -n "$log" ]] && printf 'removed\t%s\t%s\t%s\n' "$kind" "$name" "$size" >>"$log"
        log_info "removed $kind snapshot $name ($(human_bytes "$size"))"
    done < <(snapshot_prune_candidates "$dir")
    if ((!DRY_RUN)) && ((removed > 0)) && [[ -n "$log" ]]; then
        mkdir -p -- "$LOG_DIR" 2>/dev/null || true
        mv -f -- "$log" "$LOG_DIR/prune-$TIMESTAMP.log" 2>/dev/null || true
        log_ok "pruned $removed snapshot(s), reclaimed $(human_bytes "$freed")"
    else
        [[ -n "$log" ]] && rm -f -- "$log"
    fi
    return 0
}

run_snapshot() {
    local subcmd="$1" tag="$2"
    if ((DRY_RUN)); then
        printf 'DRY-RUN: mql backup snapshot %s %s\n' "$subcmd" "$tag"
        return 0
    fi
    if ((EUID != 0)); then
        sudo -n env "MQL_ROOTFS=$ROOTFS_DIR" "MQL_SNAPSHOT_DIR=$SNAPSHOT_DIR" \
            "$CHECKOUT_DIR/mql" backup snapshot "$subcmd" "$tag"
        return 0
    fi
    env "MQL_ROOTFS=$ROOTFS_DIR" "MQL_SNAPSHOT_DIR=$SNAPSHOT_DIR" \
        "$CHECKOUT_DIR/mql" backup snapshot "$subcmd" "$tag"
}

human_bytes() {
    awk -v b="$1" 'BEGIN { split("B KiB MiB GiB TiB", u, " "); i = 1; while (b >= 1024 && i < 5) { b /= 1024; i++ } printf "%.1f %s", b, u[i] }'
}

fs_avail() {
    local value
    value="$(df -P -B1 -- "$1" 2>/dev/null | awk 'NR == 2 { print $4 }' || true)"
    if [[ ! "$value" =~ ^[0-9]+$ ]]; then
        value="$(stat -f -c '%a %S' -- "$1" 2>/dev/null | awk '{ print $1 * $2 }' || true)"
    fi
    [[ "$value" =~ ^[0-9]+$ ]] && printf '%s\n' "$value"
}

fs_type() {
    local value
    value="$(findmnt -n -o FSTYPE --target "$1" 2>/dev/null | head -n 1 || true)"
    printf '%s\n' "$value"
}

fs_mountpoint() {
    local value
    value="$(findmnt -n -o TARGET --target "$1" 2>/dev/null | head -n 1 || true)"
    printf '%s\n' "$value"
}

fs_options() {
    local value
    value="$(findmnt -n -o OPTIONS --target "$1" 2>/dev/null | head -n 1 || true)"
    printf '%s\n' "$value"
}

privileged_probe() {
    if ((EUID == 0)); then
        "$@"
        return 0
    fi
    sudo -n "$@"
}

chroot_run() {
    local chroot="$ROOTFS_DIR/merged"
    if ! mountpoint -q "$chroot" 2>/dev/null; then
        env "MQL_ROOTFS=$ROOTFS_DIR" "MQL_SNAPSHOT_DIR=$SNAPSHOT_DIR" \
            "$CHECKOUT_DIR/mql" chroot --mount >/dev/null 2>&1 || return 1
    fi
    mountpoint -q "$chroot" 2>/dev/null || return 1
    privileged_probe chroot "$chroot" /usr/bin/env -i \
        PATH=/usr/sbin:/usr/bin:/sbin:/bin HOME=/root "$@"
}

tool_or_chroot() {
    local tool="$1"
    shift
    if command -v "$tool" >/dev/null 2>&1; then
        "$tool" "$@"
        return $?
    fi
    chroot_run "$tool" "$@"
}

du_bytes() {
    local value
    value="$(privileged_probe du -s --block-size=1 -- "$1" 2>/dev/null | cut -f1 || true)"
    [[ "$value" =~ ^[0-9]+$ ]] && printf '%s\n' "$value"
}

file_count() {
    local value
    value="$(privileged_probe find "$1" -xdev -printf 'x' 2>/dev/null | wc -c || true)"
    printf '%s\n' "${value// /}"
}

sha256_of() {
    sha256sum -- "$1" | cut -d' ' -f1
}

emit_file() {
    local path="$1" content="$2"
    if ((DRY_RUN)); then
        printf 'DRY-RUN: write %s\n' "$path"
        printf '%s\n' "$content"
        return 0
    fi
    mkdir -p -- "$(dirname -- "$path")" 2>/dev/null || true
    if printf '%s\n' "$content" >"$path" 2>/dev/null; then
        return 0
    fi
    if ((EUID == 0)); then
        printf '%s\n' "$content" >"$path" || return 1
        return 0
    fi
    printf '%s\n' "$content" | sudo -n tee "$path" >/dev/null
}

parse_args() {
    while (($#)); do
        case "$1" in
            --phase)
                (($# >= 2)) || die "--phase needs a value"
                PHASE="$2"
                shift 2
                ;;
            --phase=*)
                PHASE="${1#*=}"
                shift
                ;;
            --apply)
                DRY_RUN=0
                shift
                ;;
            --dry-run|-n)
                DRY_RUN=1
                shift
                ;;
            --next)
                NEXT=1
                shift
                ;;
            --rpm-dir)
                (($# >= 2)) || die "--rpm-dir needs a value"
                RPM_DIR="$2"
                shift 2
                ;;
            --rpm-dir=*)
                RPM_DIR="${1#*=}"
                shift
                ;;
            --help|-h)
                usage
                exit 0
                ;;
            *)
                printf 'unknown option: %s\n' "$1" >&2
                usage >&2
                exit 2
                ;;
        esac
    done
}

phase_valid() {
    local p
    for p in "${VALID_PHASES[@]}"; do
        [[ "$p" == "$1" ]] && return 0
    done
    return 1
}

run_phase() {
    local phase="$1" fn
    fn="phase_${phase//-/_}"
    declare -F "$fn" >/dev/null || die "phase not implemented: $phase"
    TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
    LOG_FILE="$LOG_DIR/$phase-$TIMESTAMP.log"
    if ((!DRY_RUN)); then
        mkdir -p "$LOG_DIR"
    else
        LOG_FILE=""
    fi
    if ((DRY_RUN)); then
        log_step "phase $phase (dry-run)"
    else
        log_step "phase $phase (apply)"
    fi
    "$fn"
}

check_hostname() {
    local h
    h="$(hostname -s 2>/dev/null || hostname)"
    [[ "$h" == thinkcentre* ]] || die "run this on thinkcentre.lan, found host '$h'"
    log_ok "host $h"
}

check_session() {
    [[ -d "$SESSION_ROOT" ]] || die "session root missing: $SESSION_ROOT"
    [[ -f "$LOCK_FILE" ]] || die "chain.lock missing, refusing to recreate: $LOCK_FILE"
    log_ok "session root $SESSION_ROOT"
}

check_ext_mount() {
    local fs tgt opts
    [[ -d "$EXT_MNT" ]] || die "external mountpoint missing: $EXT_MNT"
    fs="$(fs_type "$EXT_MNT")"
    [[ -n "$fs" ]] || die "no filesystem at $EXT_MNT"
    tgt="$(fs_mountpoint "$EXT_MNT")"
    [[ "$tgt" == "$EXT_MNT" ]] || die "$EXT_MNT is not a mountpoint (mounted at '$tgt')"
    [[ "$fs" == ext4 ]] || die "$EXT_MNT is $fs, expected ext4"
    opts="$(fs_options "$EXT_MNT")"
    [[ ",$opts," == *,rw,* ]] || die "$EXT_MNT is not mounted read-write"
    log_ok "external $EXT_MNT ext4 rw"
}

check_xattr_acl() {
    local probe
    probe="$WORK_DIR/.xattr-acl-probe-$$"
    if ((DRY_RUN)); then
        log_info "would check xattr/ACL support in $WORK_DIR"
        return 0
    fi
    command -v setfattr >/dev/null 2>&1 || die "setfattr not found"
    command -v setfacl >/dev/null 2>&1 || die "setfacl not found"
    install -d -m 0750 -- "$WORK_DIR"
    : >"$probe"
    setfattr -n user.mql-probe -v 1 "$probe" || die "xattr not supported on $WORK_DIR"
    [[ "$(getfattr --only-values -n user.mql-probe "$probe" 2>/dev/null)" == 1 ]] || die "xattr readback failed"
    setfacl -m "u:$(id -u):rw" "$probe" || die "ACL not supported on $WORK_DIR"
    rm -f -- "$probe"
    log_ok "xattr and ACL supported on $WORK_DIR"
}

check_space() {
    local avail
    avail="$(fs_avail "$EXT_MNT")"
    [[ -n "$avail" ]] || die "cannot read free space of $EXT_MNT"
    ((avail >= EXT_MIN_FREE)) || die "external free space $(human_bytes "$avail") below 40 GiB"
    log_ok "external free space $(human_bytes "$avail")"
    if [[ -d "$SESSION_ROOT" ]]; then
        log_info "NVMe session root free space $(human_bytes "$(fs_avail "$SESSION_ROOT")")"
    fi
}

check_lock() {
    if (exec 9<"$LOCK_FILE"; flock -n 9) 2>/dev/null; then
        log_ok "chain.lock acquirable"
    else
        die "chain.lock is held: $LOCK_FILE"
    fi
}

check_no_builders() {
    local name
    for name in mql rpmbuild dnf5 createrepo createrepo_c; do
        if pgrep -x "$name" >/dev/null 2>&1; then
            die "refusing: process '$name' is running"
        fi
    done
    log_ok "no mql/rpmbuild/dnf5/createrepo running"
}

check_target_mounts() {
    local path
    log_info "live mounts under $SESSION_ROOT:"
    findmnt -R -n -o TARGET,SOURCE,FSTYPE "$SESSION_ROOT" 2>/dev/null || log_info "  none reported"
    for path in "$WORK_DIR" "$PRIVATE_DIR" "$CHECKOUT_DIR" "$ROOTFS_DIR"; do
        if mountpoint -q "$path" 2>/dev/null; then
            die "target path is a mountpoint: $path"
        fi
        log_info "target $path on $(fs_mountpoint "$path" 2>/dev/null || printf '%s' unknown)"
    done
}

phase_preflight() {
    check_hostname
    check_session
    check_ext_mount
    check_xattr_acl
    check_space
    check_lock
    check_no_builders
    check_target_mounts
    log_ok "preflight passed"
}

phase_layout() {
    local dir
    for dir in rootfs snapshots repo staging logs rpms-out; do
        run install -d -m 0750 -- "$WORK_DIR/$dir"
    done
    log_ok "layout at $WORK_DIR"
}

seed_pkg_list() {
    local candidate
    if [[ -n "${MQL_SEED_PKG_LIST:-}" ]]; then
        [[ -f "$MQL_SEED_PKG_LIST" ]] && { printf '%s\n' "$MQL_SEED_PKG_LIST"; return 0; }
        return 1
    fi
    for candidate in package-list.txt package-list .package-list var/lib/rpm/package-list; do
        if [[ -f "$SEED_DIR/$candidate" ]]; then
            printf '%s\n' "$SEED_DIR/$candidate"
            return 0
        fi
    done
    for candidate in "$WORK_DIR/logs/seed-pkgs.txt" "$WORK_DIR/seed-pkgs.txt"; do
        if [[ -f "$candidate" ]]; then
            printf '%s\n' "$candidate"
            return 0
        fi
    done
    return 1
}

seed_rpmdb() {
    local candidate
    if [[ -n "${MQL_SEED_RPMDB:-}" ]]; then
        [[ -f "$MQL_SEED_RPMDB" ]] && { printf '%s\n' "$MQL_SEED_RPMDB"; return 0; }
        return 1
    fi
    for candidate in var/lib/rpm/rpmdb.sqlite var/lib/rpm/Packages var/lib/rpm/rpmdb.sqlite.rpmnew; do
        if [[ -f "$SEED_DIR/$candidate" ]]; then
            printf '%s\n' "$SEED_DIR/$candidate"
            return 0
        fi
    done
    return 1
}

phase_verify_seed() {
    local pkglist rpmdb got
    [[ -d "$SEED_DIR" ]] || die "seed missing: $SEED_DIR"
    pkglist="$(seed_pkg_list)" || die "package-list not found under $SEED_DIR"
    rpmdb="$(seed_rpmdb)" || die "rpmdb not found under $SEED_DIR"
    got="$(sha256_of "$pkglist")"
    [[ "$got" == "$PIN_PKG_LIST_SHA" ]] || die "package-list digest mismatch: $got"
    log_ok "package-list $pkglist"
    got="$(sha256_of "$rpmdb")"
    [[ "$got" == "$PIN_RPMDB_SHA" ]] || die "rpmdb digest mismatch: $got"
    log_ok "rpmdb $rpmdb"
    log_ok "seed verified against pinned digests"
}

add_candidates() {
    local path
    for path in "$@"; do
        [[ -e "$path" ]] && CANDIDATES+=("$path")
    done
    return 0
}

collect_candidates() {
    CANDIDATES=()
    if [[ -n "${MQL_ARCHIVE_CANDIDATES:-}" ]]; then
        while IFS= read -r line; do
            [[ -n "$line" ]] && CANDIDATES+=("$line")
        done <<<"$MQL_ARCHIVE_CANDIDATES"
        return 0
    fi
    add_candidates "$PRIVATE_DIR/rootfs/base.failed-rsync-"* "$PRIVATE_DIR/rootfs/base.unverified-"* \
        "$PRIVATE_DIR/rootfs/base.staging"
    add_candidates "$SESSION_ROOT/evidence/dev/iso."*
}

sort_candidates_by_size() {
    local path
    SORTED=()
    while IFS= read -r path; do
        [[ -n "$path" ]] && SORTED+=("$path")
    done < <(
        for path in "${CANDIDATES[@]}"; do
            printf '%s\t%s\n' "$(du_bytes "$path")" "$path"
        done | sort -n -k1,1 | cut -f2-
    )
    return 0
}

archive_dest() {
    printf '%s/%s\n' "$ARCHIVE_DIR" "$(basename -- "$1")"
}

verify_archive_copy() {
    local src="$1" dest="$2" count_src count_dest diff
    count_src="$(file_count "$src")"
    count_dest="$(file_count "$dest")"
    [[ "$count_src" == "$count_dest" ]] || die "file count mismatch for $src: $count_src vs $count_dest"
    diff="$(rsync_priv -aHAX --numeric-ids -n --checksum --itemize-changes -- "$src"/ "$dest"/ 2>&1)"
    [[ -z "$diff" ]] || die "rsync checksum diff not empty for $src"
}

copy_candidate() {
    local src="$1" dest name size manifest
    name="$(basename -- "$src")"
    dest="$(archive_dest "$src")"
    size="$(du_bytes "$src")"
    manifest="$ARCHIVE_DIR/$name.manifest.txt"
    if mountpoint -q "$src" 2>/dev/null; then
        die "candidate is a mountpoint, refusing: $src"
    fi
    if [[ -e "$dest" ]]; then
        [[ -f "$manifest" ]] || die "archive target exists without manifest, refusing to overwrite: $dest"
        log_warn "archive already present, verifying: $dest"
        if ((DRY_RUN)); then
            printf 'DRY-RUN: verify %s against %s\n' "$dest" "$src"
        else
            verify_archive_copy "$src" "$dest"
        fi
    else
        log_step "copy $name ($(human_bytes "$size")) to $dest"
        if ((DRY_RUN)); then
            printf 'DRY-RUN: sudo -n rsync -aHAX --numeric-ids -- %q/ %q/\n' "$src" "$dest"
        else
            mkdir -p -- "$ARCHIVE_DIR"
            rsync_priv -aHAX --numeric-ids -- "$src"/ "$dest"/ >>"$LOG_FILE" 2>&1
            verify_archive_copy "$src" "$dest"
        fi
    fi
    emit_file "$manifest" "source: $src
dest: $dest
bytes: $size
files: $(file_count "$src")
rsync_checksum_diff: empty
created: $TIMESTAMP"
    log_ok "archive $name verified; original kept at $src"
}

phase_archive_copy() {
    local avail path size total=0 copied=0 skipped=()
    collect_candidates
    ((${#CANDIDATES[@]} > 0)) || { log_warn "no archive candidates found"; return 0; }
    sort_candidates_by_size
    avail="$(fs_avail "$EXT_MNT")"
    [[ -n "$avail" ]] || die "cannot read free space of $EXT_MNT"
    for path in "${SORTED[@]}"; do
        size="$(du_bytes "$path")" || size=""
        [[ "$size" =~ ^[0-9]+$ ]] || die "cannot measure candidate size: $path"
        total=$((total + size))
    done
    log_info "planning $((${#SORTED[@]})) candidate(s) smallest first, $(human_bytes "$total") of disk usage"
    log_info "free $(human_bytes "$avail"), reserving $(human_bytes "$ARCHIVE_HEADROOM") headroom throughout"
    for path in "${SORTED[@]}"; do
        size="$(du_bytes "$path")" || size=""
        if ((avail - size < ARCHIVE_HEADROOM)); then
            log_warn "skipping $(basename -- "$path") ($(human_bytes "$size")): it would leave less than $(human_bytes "$ARCHIVE_HEADROOM") free"
            skipped+=("$path")
            continue
        fi
        copy_candidate "$path"
        avail=$((avail - size))
        copied=$((copied + 1))
        log_info "$(human_bytes "$avail") remains free after $(basename -- "$path")"
    done
    if ((${#skipped[@]} > 0)); then
        log_warn "$copied candidate(s) archived; ${#skipped[@]} left in place for lack of space:"
        for path in "${skipped[@]}"; do
            printf '  %s (%s)\n' "$path" "$(human_bytes "$(du_bytes "$path" || printf 0)")" >&2
        done
        log_warn "free space on $EXT_MNT, then rerun this phase; nothing was deleted"
        return 0
    fi
    log_warn "originals were NOT deleted. Remove them manually once you accept the archive copies:"
    for path in "${SORTED[@]}"; do
        printf '  %s (%s)\n' "$path" "$(human_bytes "$(du_bytes "$path" || printf 0)")" >&2
    done
    log_ok "archive-copy complete"
}

read_var() {
    local key="$1" file="$2"
    sed -n "s/^${key}=//p" "$file" | tail -n 1
}

upsert_var() {
    local key="$1" value="$2" file="$3"
    if grep -q "^${key}=" "$file"; then
        sed -i "s|^${key}=.*|${key}=${value}|" "$file"
    else
        printf '%s=%s\n' "$key" "$value" >>"$file"
    fi
}

phase_configure() {
    local mqllocal backup key want got proof
    mqllocal="$CHECKOUT_DIR/mql.local"
    [[ -f "$mqllocal" ]] || die "mql.local not found: $mqllocal"
    backup="$mqllocal.bak-$TIMESTAMP"
    log_step "back up $mqllocal to $backup"
    run cp -a -- "$mqllocal" "$backup"
    if ((DRY_RUN)); then
        printf 'DRY-RUN: set MQL_ROOTFS=%s\n' "$ROOTFS_DIR"
        printf 'DRY-RUN: set MQL_SNAPSHOT_DIR=%s\n' "$SNAPSHOT_DIR"
        printf 'DRY-RUN: set MQL_REPO_DEST=%s\n' "$REPO_DEST"
        printf 'DRY-RUN: create %s/{base,layers/upper,layers/work,merged,repo}\n' "$ROOTFS_DIR"
        printf 'DRY-RUN: %s config\n' "$CHECKOUT_DIR/mql"
        return 0
    fi
    upsert_var MQL_ROOTFS "$ROOTFS_DIR" "$mqllocal"
    upsert_var MQL_SNAPSHOT_DIR "$SNAPSHOT_DIR" "$mqllocal"
    upsert_var MQL_REPO_DEST "$REPO_DEST" "$mqllocal"
    for key in base layers/upper layers/work merged repo; do
        [[ -d "$ROOTFS_DIR/$key" ]] || run install -d -m 0750 -- "$ROOTFS_DIR/$key"
    done
    for key in MQL_ROOTFS MQL_SNAPSHOT_DIR MQL_REPO_DEST; do
        case "$key" in
            MQL_ROOTFS) want="$ROOTFS_DIR" ;;
            MQL_SNAPSHOT_DIR) want="$SNAPSHOT_DIR" ;;
            MQL_REPO_DEST) want="$REPO_DEST" ;;
        esac
        got="$(read_var "$key" "$mqllocal")"
        [[ "$got" == "$want" ]] || die "$key is '$got', expected '$want'"
    done
    if grep -q '/mnt/maquilinux' "$mqllocal"; then
        die "mql.local still refers to /mnt/maquilinux"
    fi
    proof="$(env MQL_ROOTFS="$ROOTFS_DIR" MQL_SNAPSHOT_DIR="$SNAPSHOT_DIR" MQL_REPO_DEST="$REPO_DEST" "$CHECKOUT_DIR/mql" config 2>&1)" || die "mql config failed"
    printf '%s\n' "$proof"
    if grep -qE '/mnt/maquilinux|/dev/nvme' <<<"$proof"; then
        die "mql config still reports a live or NVMe path"
    fi
    log_ok "private configuration active"
}

kernel_expected_sha() {
    local sums tmp hash
    if [[ -n "${MQL_KERNEL_SHA256:-}" ]]; then
        printf '%s\n' "${MQL_KERNEL_SHA256,,}"
        return 0
    fi
    sums="${MQL_KERNEL_SUMS_FILE:-}"
    tmp=""
    if [[ -z "$sums" ]]; then
        tmp="$(mktemp -d)"
        sums="$tmp/sha256sums.asc"
        if ! curl -fsSL --proto '=https' --tlsv1.2 -o "$sums" "$KERNEL_SUMS_URL"; then
            rm -rf -- "$tmp"
            return 1
        fi
    fi
    report_sums_signature "$sums"
    hash="$(awk -v f="$KERNEL_TARBALL" '$2 == f { print $1 }' "$sums" | head -n 1)"
    [[ -n "$tmp" ]] && rm -rf -- "$tmp"
    [[ "$hash" =~ ^[0-9a-f]{64}$ ]] || return 1
    printf '%s\n' "$hash"
}

report_sums_signature() {
    local sums="$1" keys
    [[ -f "$sums" ]] || return 0
    if ! command -v gpg >/dev/null 2>&1; then
        log_warn "gpg absent; digest comes from $KERNEL_SUMS_URL without signature checking"
        return 0
    fi
    keys="$(gpg --list-keys --with-colons 2>/dev/null | awk -F: '$1 == "pub" { print $5 }' | head -n 1)"
    if [[ -z "$keys" ]]; then
        log_warn "no kernel.org release key in the local keyring; digest comes from $KERNEL_SUMS_URL"
        return 0
    fi
    if gpg --verify "$sums" >/dev/null 2>&1; then
        log_ok "kernel.org sha256sums.asc signature verified"
    else
        log_warn "kernel.org sha256sums.asc signature did not verify; digest comes from $KERNEL_SUMS_URL"
    fi
}

find_kernel_tarball() {
    local root candidate
    for root in "$CHECKOUT_DIR" "$PROJECT_ROOT"; do
        for candidate in "$root/packages/linux-api-headers/sources/$KERNEL_TARBALL" \
            "$root/packages/linux/sources/$KERNEL_TARBALL" "$root/SOURCES/$KERNEL_TARBALL"; do
            [[ -f "$candidate" ]] && { printf '%s\n' "$candidate"; return 0; }
        done
    done
    return 1
}

same_file() {
    local a b
    [[ -e "$1" && -e "$2" ]] || return 1
    a="$(readlink -f -- "$1" 2>/dev/null)" || return 1
    b="$(readlink -f -- "$2" 2>/dev/null)" || return 1
    [[ -n "$a" && "$a" == "$b" ]]
}

sync_file() {
    local src="$1" dest="$2" label="$3"
    [[ -f "$src" ]] || die "$label missing: $src"
    if same_file "$src" "$dest"; then
        log_info "$label already in place (same file): $dest"
        return 0
    fi
    if [[ -f "$dest" ]] && cmp -s -- "$src" "$dest"; then
        log_info "$label already up to date: $dest"
        return 0
    fi
    if ((DRY_RUN)); then
        printf 'DRY-RUN: install -m 0644 %q %q\n' "$src" "$dest"
        return 0
    fi
    [[ -d "$(dirname -- "$dest")" ]] || die "destination directory missing: $(dirname -- "$dest")"
    install -m 0644 -- "$src" "$dest"
    log_ok "$label synced to $dest"
}

sync_headers_spec() {
    local spec dest
    spec="$(project_spec_file linux-api-headers)" || die "linux-api-headers.spec missing"
    dest="$CHECKOUT_DIR/packages/linux-api-headers/linux-api-headers.spec"
    if [[ ! -d "$CHECKOUT_DIR/packages/linux-api-headers" ]]; then
        dest="$CHECKOUT_DIR/SPECS/linux-api-headers.spec"
    fi
    sync_file "$spec" "$dest" "linux-api-headers.spec"
}

kernel_source_apply() {
    local tarball expected dest part
    dest="$CHECKOUT_DIR/SOURCES/$KERNEL_TARBALL"
    if [[ -d "$CHECKOUT_DIR/packages/linux-api-headers" ]]; then
        dest="$CHECKOUT_DIR/packages/linux-api-headers/sources/$KERNEL_TARBALL"
        mkdir -p -- "${dest%/*}"
    fi
    expected="$(kernel_expected_sha)" || die "no kernel.org checksum source available; set MQL_KERNEL_SHA256 to the published digest"
    log_info "kernel.org sha256 for $KERNEL_TARBALL: $expected"
    if tarball="$(find_kernel_tarball)"; then
        log_info "reusing $tarball"
        if [[ "$(sha256_of "$tarball")" != "$expected" ]]; then
            die "kernel tarball digest mismatch: $tarball"
        fi
        if [[ -f "$tarball.sign" ]]; then
            if gpg --verify "$tarball.sign" "$tarball" >/dev/null 2>&1; then
                log_ok "kernel tarball signature verified"
            else
                log_warn "kernel.org signing keys unavailable; digest came from $KERNEL_SUMS_URL"
            fi
        else
            log_warn "no .tar.sign beside $tarball; digest came from $KERNEL_SUMS_URL"
        fi
        sync_file "$tarball" "$dest" "$KERNEL_TARBALL"
        log_ok "kernel tarball verified"
        return 0
    fi
    part="$dest.part"
    [[ -d "${dest%/*}" ]] || die "private checkout source directory missing: ${dest%/*}"
    curl -fL --proto '=https' --tlsv1.2 -o "$part" "$KERNEL_BASE_URL/$KERNEL_TARBALL" || die "kernel tarball download failed"
    if [[ "$(sha256_of "$part")" != "$expected" ]]; then
        rm -f -- "$part"
        die "downloaded kernel tarball digest mismatch"
    fi
    mv -- "$part" "$dest"
    log_ok "kernel tarball downloaded and verified: $dest"
}

phase_build_headers() {
    sync_headers_spec
    if ((DRY_RUN)); then
        printf 'DRY-RUN: verify %s against kernel.org sha256sums.asc\n' "$KERNEL_TARBALL"
        printf 'DRY-RUN: exec 9<"%s"; flock -n 9\n' "$LOCK_FILE"
        printf 'DRY-RUN: sudo -n unshare -m --propagation private -- bash %q --internal-build-headers\n' "$SELF"
        return 0
    fi
    kernel_source_apply
    with_lock_ns --internal-build-headers
}

with_lock_ns() {
    local -a elev=() fwd=()
    if ((DRY_RUN)); then
        printf 'DRY-RUN:'
        printf ' %q' "$@"
        printf '\n'
        return 0
    fi
    command -v unshare >/dev/null 2>&1 || die "unshare not found; refusing to build outside a private mount namespace"
    fwd=(
        "MQL_SESSION_ROOT=$SESSION_ROOT"
        "MQL_EXT_MNT=$EXT_MNT"
        "MQL_PRIVATE_DIR=$PRIVATE_DIR"
        "MQL_WORK_DIR=$WORK_DIR"
        "MQL_CHECKOUT=$CHECKOUT_DIR"
        "MQL_LOCK_FILE=$LOCK_FILE"
        "MQL_CERT_FILE=$CERT_FILE"
        "MQL_SEED_DIR=$SEED_DIR"
        "MQL_PRIVATE_ROOTFS=$ROOTFS_DIR"
        "MQL_PRIVATE_SNAPSHOTS=$SNAPSHOT_DIR"
        "MQL_PRIVATE_REPO_DEST=$REPO_DEST"
        "MQL_BOOTSTRAP_LOG_DIR=$LOG_DIR"
    )
    if ((EUID != 0)); then
        elev=(sudo -n)
    fi
    (
        exec 9<"$LOCK_FILE"
        flock -n 9 || { printf 'chain.lock is held: %s\n' "$LOCK_FILE" >&2; exit 21; }
        "${elev[@]}" unshare -m --propagation private -- env "${fwd[@]}" bash "$SELF" "$@"
    )
}

query_root() {
    local root="$1"
    shift
    if command -v rpm >/dev/null 2>&1; then
        rpm --root "$root" "$@"
        return $?
    fi
    [[ -x "$root/usr/bin/rpm" ]] || return 1
    privileged_probe chroot "$root" /usr/bin/env -i \
        PATH=/usr/sbin:/usr/bin:/sbin:/bin HOME=/root rpm "$@" 2>/dev/null
}

query_base() {
    if mountpoint -q "$ROOTFS_DIR/merged" 2>/dev/null; then
        query_root "$ROOTFS_DIR/merged" "$@"
        return $?
    fi
    query_root "$ROOTFS_DIR/base" "$@"
}

headers_rpm() {
    find "$CHECKOUT_DIR/RPMS" -type f -name 'linux-api-headers-*.rpm' -printf '%T@ %p\n' 2>/dev/null \
        | sort -n | tail -n 1 | cut -d' ' -f2-
}

rpm_list_payload() {
    local rpm="$1" relative listed
    if command -v rpm >/dev/null 2>&1; then
        listed="$(rpm -qlp "$rpm" 2>/dev/null)" && [[ -n "$listed" ]] && {
            printf '%s\n' "$listed"
            return 0
        }
    fi
    case "$rpm" in
        "$CHECKOUT_DIR"/*) relative="/workspace/${rpm#"$CHECKOUT_DIR"/}" ;;
        *) return 1 ;;
    esac
    chroot_run rpm -qlp "$relative"
}

verify_headers_rpm() {
    local rpm="$1" paths unexpected
    [[ -n "$rpm" && -f "$rpm" ]] || die "linux-api-headers RPM not found under $CHECKOUT_DIR/RPMS"
    paths="$(rpm_list_payload "$rpm")" || die "cannot list the RPM payload: no host rpm and no mounted chroot rpm"
    paths="$(sed 's#^/##' <<<"$paths")"
    if ! grep -qx 'usr/include/linux/limits.h' <<<"$paths"; then
        die "RPM payload lacks usr/include/linux/limits.h: $rpm"
    fi
    unexpected="$(grep -vE '^usr/include(/|$)' <<<"$paths" | grep -v '^$' || true)"
    if [[ -n "$unexpected" ]]; then
        printf '%s\n' "$unexpected" >&2
        die "unexpected paths in RPM payload: $rpm"
    fi
    log_ok "RPM payload restricted to usr/include: $rpm"
}

write_handoff() {
    local phase="$1" rpm="$2" sha content
    sha="$(sha256_of "$rpm")"
    if ((!DRY_RUN)); then
        mkdir -p -- "$LOG_DIR"
    fi
    content="phase: $phase
rpm: $rpm
sha256: $sha
built_on: $(hostname -s 2>/dev/null || hostname)
sign_on: rog
sign_command: ./scripts/sign-preview-rpms.sh <automation-subkey-fingerprint>
primary_fingerprint: $PRIMARY_FP
note: pass the full 40-hex automation subkey fingerprint; the primary key stays offline"
    emit_file "$LOG_DIR/$phase-$(basename -- "$rpm").sha256" "$sha  $rpm"
    emit_file "$LOG_DIR/HANDOFF.txt" "$content"
    printf '%s\n' "$content"
}

mql_run() {
    env "MQL_ROOTFS=$ROOTFS_DIR" \
        "MQL_SNAPSHOT_DIR=$SNAPSHOT_DIR" \
        "MQL_REPO_DEST=$REPO_DEST" \
        "$CHECKOUT_DIR/mql" "$@"
}

# mql build snapshots the upper layer itself (create-upper pre-/post-<spec>),
# so this only prepares the chroot the build needs.
prepare_build_chroot() {
    ensure_build_chroot_mounted
}

ensure_build_chroot_mounted() {
    local merged="$ROOTFS_DIR/merged"
    if mountpoint -q "$merged" 2>/dev/null; then
        log_info "overlay already mounted at $merged; refreshing the bind mounts"
    fi
    mql_run chroot --mount || die "could not mount the build chroot at $merged"
    mountpoint -q "$merged" 2>/dev/null \
        || die "chroot mount reported success but $merged is not a mountpoint"
    mountpoint -q "$merged/workspace" 2>/dev/null \
        || die "chroot is mounted but $merged/workspace is not a bind mount"
    log_ok "build chroot ready at $merged"
}

internal_build_headers() {
    local rpm
    [[ -d "$CHECKOUT_DIR" ]] || die "private checkout missing: $CHECKOUT_DIR"
    prune_snapshots
    guard_build_space || die "refusing to build linux-api-headers: external free space is below the floor"
    prepare_build_chroot
    mql_run build linux-api-headers || die "linux-api-headers build failed"
    rpm="$(headers_rpm)"
    verify_headers_rpm "$rpm"
    if "$CHECKOUT_DIR/mql" lint fhs "$rpm" >/dev/null 2>&1; then
        log_ok "lint fhs passed"
    else
        log_warn "lint fhs unavailable or failed; inspect $rpm"
    fi
    write_handoff build-headers "$rpm"
    log_ok "build-headers complete; sign the RPM on rog before continuing"
}

stage_rpm_into_workspace() {
    local source_rpm="$1" target
    target="$CHECKOUT_DIR/RPMS/x86_64/$(basename -- "$source_rpm")"
    if [[ -f "$target" ]] && cmp -s -- "$source_rpm" "$target"; then
        log_info "already staged: $(basename -- "$target")"
        return 0
    fi
    mkdir -p "$CHECKOUT_DIR/RPMS/x86_64" || return 1
    if [[ -f "$target" ]]; then
        privileged_probe rm -f -- "$target" || return 1
    fi
    cp -f -- "$source_rpm" "$target" || privileged_probe install -m 0644 -- "$source_rpm" "$target"
}

verify_signed_rpms() {
    local dir="$1" f out
    [[ -d "$dir" ]] || die "RPM directory missing: $dir"
    [[ -f "$CERT_FILE" ]] || die "pinned certificate missing: $CERT_FILE"
    RPMS=()
    while IFS= read -r f; do
        RPMS+=("$f")
    done < <(find "$dir" -maxdepth 1 -type f -name '*.rpm' | sort)
    ((${#RPMS[@]} > 0)) || die "no RPMs in $dir"
    if command -v rpmkeys >/dev/null 2>&1; then
        verify_signed_rpms_on_host
        return 0
    fi
    verify_signed_rpms_in_chroot
}

verify_signed_rpms_on_host() {
    local tmpdb f out
    tmpdb="$(mktemp -d)"
    rpmkeys --dbpath "$tmpdb" --define '_keyring rpmdb' --import "$CERT_FILE" >/dev/null 2>&1 \
        || { rm -rf -- "$tmpdb"; die "could not import pinned certificate"; }
    for f in "${RPMS[@]}"; do
        out="$(rpmkeys --dbpath "$tmpdb" --define '_keyring rpmdb' --checksig --verbose "$f" 2>&1)" || true
        check_signed_verdict "$f" "$out" || { rm -rf -- "$tmpdb"; return 1; }
    done
    rm -rf -- "$tmpdb"
}

# The pinned certificate may be outside the shared checkout.
import_chroot_certificate() {
    chroot_run sh -ec '
        cert=$(mktemp)
        trap "rm -f -- \"$cert\"" EXIT
        cat >"$cert"
        "$@" --import "$cert"
    ' sh "$@" <"$CERT_FILE"
}
verify_signed_rpms_in_chroot() {
    local f relative out keyring
    prepare_build_chroot
    keyring="/tmp/mql-verify-$TIMESTAMP"
    chroot_run mkdir -p "$keyring" || die "cannot prepare an isolated keyring in the chroot"
    import_chroot_certificate rpmkeys --dbpath "$keyring" --define '_keyring rpmdb' >/dev/null 2>&1 \
        || die "could not import pinned certificate inside the chroot"
    for f in "${RPMS[@]}"; do
        if [[ "$f" != "$CHECKOUT_DIR"/* ]]; then
            stage_rpm_into_workspace "$f" ||
                die "could not stage $f into the shared workspace"
            f="$CHECKOUT_DIR/RPMS/x86_64/$(basename -- "$f")"
        fi
        relative="/workspace/${f#"$CHECKOUT_DIR"/}"
        out="$(chroot_run rpmkeys --dbpath "$keyring" --define '_keyring rpmdb' --checksig --verbose "$relative" 2>&1)" || true
        check_signed_verdict "$f" "$out" || return 1
    done
    chroot_run rm -rf -- "$keyring" >/dev/null 2>&1 || true
}

check_signed_verdict() {
    local f="$1" out="$2"
    if grep -qE 'NOKEY|NOTOK|BAD|MISSING' <<<"$out"; then
        printf '%s\n' "$out" >&2
        die "signature verification failed: $f"
    fi
    if ! grep -q 'OK' <<<"$out"; then
        printf '%s\n' "$out" >&2
        die "no OK verdict from rpmkeys: $f"
    fi
    log_ok "verified $(basename -- "$f")"
}


repo_bind_dir() {
    local source
    source="$(findmnt -n -o SOURCE --target "$ROOTFS_DIR/merged/mnt/repo" 2>/dev/null | tail -n 1 || true)"
    case "$source" in
        *'['*']') source="${source#*[}"; printf '%s\n' "${source%]}" ;;
        *) printf '%s\n' "$CHECKOUT_DIR/RPMS" ;;
    esac
}

republish_rpm() {
    local source_rpm="$1" dir target
    dir="$(repo_bind_dir)"
    target="$dir/x86_64/$(basename -- "$source_rpm")"
    if [[ -f "$target" ]] && cmp -s -- "$source_rpm" "$target"; then
        return 0
    fi
    mkdir -p "$dir/x86_64" || return 1
    if [[ -f "$target" ]]; then
        privileged_probe rm -f -- "$target" || return 1
    fi
    cp -f -- "$source_rpm" "$target" || privileged_probe install -m 0644 -- "$source_rpm" "$target"
}

install_into_chroot() {
    local f relative
    RPMS_STAGED=()
    prepare_build_chroot
    import_chroot_certificate rpm || die "could not import the pinned certificate into the chroot rpmdb"
    for f in "${RPMS[@]}"; do
        republish_rpm "$f" || die "could not publish $f into the chroot repo"
        RPMS_STAGED+=("/mnt/repo/x86_64/$(basename -- "$f")")
    done
    chroot_run dnf5 --disablerepo='*' --setopt=gpgcheck=1 \
        --setopt=localpkg_gpgcheck=1 --setopt=install_weak_deps=False \
        --setopt=optional_metadata_types=filelists \
        -y install "${RPMS_STAGED[@]}" || die "dnf5 refused or failed to install ${RPMS_STAGED[*]}"
    for f in "${RPMS[@]}"; do
        log_ok "installed $(basename -- "$f")"
    done
}

phase_install_signed() {
    local base
    [[ -n "$RPM_DIR" ]] || die "--phase install-signed needs --rpm-dir DIR"
    base="$ROOTFS_DIR/base"
    if ((DRY_RUN)); then
        [[ -d "$RPM_DIR" ]] || die "RPM directory missing: $RPM_DIR"
        printf 'DRY-RUN: verify every RPM in %q with rpmkeys --checksig --verbose and an isolated keyring\n' "$RPM_DIR"
        printf 'DRY-RUN: rpm --root %q --import %q\n' "$base" "$CERT_FILE"
        printf 'DRY-RUN: dnf5 --installroot=%q --disablerepo=* --setopt=gpgcheck=1 --setopt=localpkg_gpgcheck=1 -y install <signed rpms>\n' "$base"
        printf 'DRY-RUN: pre/post snapshots around the install\n'
        return 0
    fi
    [[ -d "$base" ]] || die "private base missing: $base"
    verify_signed_rpms "$RPM_DIR"
    run_snapshot create-upper "pre-install-signed-$TIMESTAMP"
    install_into_chroot
    run_snapshot create-upper "post-install-signed-$TIMESTAMP"
    log_ok "signed RPMs verified and installed into the private rootfs"
}

order_names() {
    local line
    [[ -f "$ORDER_FILE" ]] || die "bootstrap order missing: $ORDER_FILE"
    while IFS= read -r line; do
        line="${line%%#*}"
        line="$(printf '%s' "$line" | tr -d '[:space:]')"
        [[ -n "$line" ]] && printf '%s\n' "$line"
    done <"$ORDER_FILE"
    return 0
}

spec_pkg_name() {
    local spec
    spec="$(project_spec_file "$1")" || return 1
    sed -n 's/^Name:[[:space:]]*//p' "$spec" | head -n 1 | tr -d ' '
}

is_installed() {
    local pkg spec version release
    pkg="$(spec_pkg_name "$1")"
    [[ -n "$pkg" ]] || return 1
    spec="$(project_spec_file "$1")" || return 1
    version="$(sed -n 's/^Version:[[:space:]]*//p' "$spec" | head -n 1 | tr -d ' ')"
    release="$(sed -n 's/^Release:[[:space:]]*//p' "$spec" | head -n 1 | tr -d ' ')"
    release="${release//%\{?dist\}/}"
    query_base -q --qf '%{version}-%{release}\n' "$pkg" 2>/dev/null | grep -qxF "$version-$release"
}

requires_satisfied() {
    local spec dep
    spec="$(project_spec_file "$1")" || return 1
    while IFS= read -r dep; do
        dep="${dep#"${dep%%[![:space:]]*}"}"
        dep="${dep%%[[:space:]]*}"
        dep="${dep%%[<>=]*}"
        [[ -n "$dep" ]] || continue
        case "$dep" in
            rpmlib*|/*) continue ;;
        esac
        if ! query_base -q --whatprovides "$dep" >/dev/null 2>&1; then
            ((REQUIRES_QUIET)) || log_info "  missing BuildRequires for $1: $dep"
            return 1
        fi
    done < <(sed -n 's/^BuildRequires:[[:space:]]*//p' "$spec" | tr ',' '\n')
    return 0
}

built_rpm() {
    local name="$1"
    find "$CHECKOUT_DIR/RPMS" -type f -name "${name}-[0-9]*.rpm" -printf '%T@ %p\n' 2>/dev/null \
        | sort -n | tail -n 1 | cut -d' ' -f2-
}

built_rpms() {
    local name="$1" spec sub base
    spec="$(project_spec_file "$name")" || return 0
    [[ -f "$spec" ]] || return 0
    while IFS= read -r sub; do
        [[ -n "$sub" ]] || continue
        while IFS= read -r base; do
            [[ -n "$base" ]] && printf '%s\n' "$base"
        done < <(find "$CHECKOUT_DIR/RPMS" -type f -name "${sub}-[0-9]*.rpm" 2>/dev/null | sort)
    done < <(spec_package_names "$name")
    return 0
}

spec_package_names() {
    local name="$1" spec main sub
    spec="$(project_spec_file "$name")" || return 1
    main="$(sed -n 's/^Name:[[:space:]]*//p' "$spec" | head -n 1 | tr -d ' ')"
    [[ -n "$main" ]] && printf '%s\n' "$main"
    while IFS= read -r sub; do
        [[ -n "$sub" ]] || continue
        case "$sub" in
            "$main"|"$main"-*) printf '%s\n' "$sub" ;;
            *) printf '%s-%s\n' "$main" "$sub" ;;
        esac
    done < <(sed -n 's/^%package[[:space:]]\+-n[[:space:]]\+\([^[:space:]]*\).*/\1/p' "$spec")
    while IFS= read -r sub; do
        [[ -n "$sub" ]] || continue
        printf '%s-%s\n' "$main" "$sub"
    done < <(sed -n 's/^%package[[:space:]]\+\([^-[:space:]][^[:space:]]*\).*/\1/p' "$spec")
    return 0
}

internal_build_spec() {
    local name="$1" rpm main="" rpms=() f
    project_spec_file "$name" >/dev/null || die "spec missing: $name"
    prune_snapshots
    guard_build_space || die "refusing to build $name: external free space is below the floor"
    prepare_build_chroot
    mql_run build "$name" || die "build failed: $name"
    mapfile -t rpms < <(built_rpms "$name")
    ((${#rpms[@]} > 0)) || die "no RPM produced for $name"
    main="$(built_rpm "$name")"
    [[ -n "$main" && -f "$main" ]] || die "no main RPM produced for $name"
    for f in "${rpms[@]}"; do
        write_handoff bootstrap-chain "$f"
    done
    log_ok "$name built ${#rpms[@]} RPM(s); sign every one on rog and install before the next package"
}

phase_bootstrap_chain() {
    local name
    while IFS= read -r name; do
        if ! project_spec_file "$name" >/dev/null; then
            log_info "skip $name: no spec"
            continue
        fi
        if is_installed "$name"; then
            log_info "installed $name"
            continue
        fi
        if ! requires_satisfied "$name"; then
            log_warn "blocked $name: BuildRequires not satisfied"
            continue
        fi
        if ((NEXT)); then
            log_ok "next: $name"
            if ((DRY_RUN)); then
                printf 'DRY-RUN: exec 9<"%s"; flock -n 9; unshare -m -- bash %q --internal-build-spec %s\n' "$LOCK_FILE" "$SELF" "$name"
                return 0
            fi
            with_lock_ns --internal-build-spec "$name"
            return 0
        fi
        log_info "buildable now: $name (rerun with --next to build it)"
        return 0
    done < <(order_names)
    log_warn "no buildable package left in $ORDER_FILE"
}

phase_status() {
    local name installed built total next
    installed=0
    built=0
    total=0
    next=""
    log_step "bootstrap progress"
    while IFS= read -r name; do
        total=$((total + 1))
        if ! project_spec_file "$name" >/dev/null; then
            printf '  %-24s no-spec\n' "$name"
            continue
        fi
        if is_installed "$name"; then
            installed=$((installed + 1))
            printf '  %-24s installed\n' "$name"
        elif [[ -n "$(built_rpm "$name")" ]]; then
            built=$((built + 1))
            printf '  %-24s built-unsigned\n' "$name"
            if [[ -z "$next" ]] && { REQUIRES_QUIET=1; requires_satisfied "$name"; }; then
                next="sign and install the built $name RPM, then run --phase bootstrap-chain --next --apply"
            fi
        else
            printf '  %-24s missing\n' "$name"
            if [[ -z "$next" ]] && { REQUIRES_QUIET=1; requires_satisfied "$name"; }; then
                next="run --phase bootstrap-chain --next --apply (builds $name)"
            fi
        fi
    done < <(order_names)
    printf '  total %s, installed %s, built-unsigned %s\n' "$total" "$installed" "$built"
    log_step "disk usage"
    df -h -- "$WORK_DIR" 2>/dev/null || log_warn "external path missing: $WORK_DIR"
    df -h -- "$SESSION_ROOT" 2>/dev/null || log_warn "session root missing: $SESSION_ROOT"
    if guard_build_space; then
        log_ok "external free space meets the $((BUILD_MIN_FREE / 1073741824)) GiB build floor"
    else
        log_warn "free space is below the build floor; prune snapshots or move data before the next build"
        next="free external space to at least $((BUILD_MIN_FREE / 1073741824)) GiB before the next build"
    fi
    if [[ -z "$next" ]]; then
        next="none; every ordered package is installed or nothing else is buildable"
    fi
    log_info "next action: $next"
}

main() {
    if [[ "${1:-}" == --internal-build-headers ]]; then
        DRY_RUN=0
        shift
        LOG_FILE="$LOG_DIR/build-headers-internal-$(date +%Y%m%d-%H%M%S).log"
        internal_build_headers "$@"
        return 0
    fi
    if [[ "${1:-}" == --internal-build-spec ]]; then
        DRY_RUN=0
        shift
        LOG_FILE="$LOG_DIR/bootstrap-chain-internal-$(date +%Y%m%d-%H%M%S).log"
        internal_build_spec "$@"
        return 0
    fi
    parse_args "$@"
    [[ -n "$PHASE" ]] || { usage >&2; exit 2; }
    if [[ "$PHASE" == all-safe ]]; then
        local p
        for p in "${SAFE_PHASES[@]}"; do
            run_phase "$p"
        done
        return 0
    fi
    phase_valid "$PHASE" || { printf 'unknown phase: %s\n' "$PHASE" >&2; exit 2; }
    run_phase "$PHASE"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
fi
