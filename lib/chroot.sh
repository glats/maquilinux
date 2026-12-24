#!/usr/bin/env bash
# lib/chroot.sh - Overlay chroot management for Maqui Linux

set -euo pipefail

# Guard against multiple sourcing
if [[ -n "${MQL_CHROOT_SOURCED:-}" ]]; then
    return 0
fi
readonly MQL_CHROOT_SOURCED=1

# Load common functions
source "$MQL_PROJECT_ROOT/lib/common.sh"

# ============================================================================
# Mount / Unmount
# ============================================================================

mql_mount_missing() {
    local sudo_cmd="$1" target="${!#}" wanted="" current="" previous=""
    shift
    local arg
    for arg in "$@"; do
        [[ "$arg" == "$target" ]] && break
        previous="$arg"
    done
    case "$*" in
        *--bind*) wanted="$previous" ;;
    esac
    if mountpoint -q "$target" 2>/dev/null; then
        if [[ -n "$wanted" ]]; then
            current="$(findmnt -rn -o SOURCE --target "$target" 2>/dev/null | head -n 1)"
            case "$current" in
                *"[$wanted]") return 0 ;;
                *'['*']') "$sudo_cmd" umount -l -- "$target" 2>/dev/null || return 1 ;;
                *) return 0 ;;
            esac
        else
            return 0
        fi
    fi
    "$sudo_cmd" mount "$@" || return 1
}

# mql_chroot_mount [disk_path]
# Mount overlayfs + virtual filesystems + workspace bind mount.
mql_chroot_mount() {
    local disk="${1:-$(get_rootfs_path)}"
    local sudo_cmd day
    sudo_cmd="$(find_sudo)" || { log_error "sudo not found"; return 1; }

    if ! mountpoint -q "$disk/merged" 2>/dev/null; then
        day="$(date +%Y%m%d-%H%M%S)" || return 1
        MQL_ROOTFS="$disk" "$MQL_PROJECT_ROOT/mql" backup snapshot create-upper "mount-$day" || return 1

        log_step "Mounting overlay at $disk/merged"
        "$sudo_cmd" mkdir -p "$disk/layers/upper" "$disk/layers/work" "$disk/merged" || return 1

        # Mount overlayfs
        "$sudo_cmd" mount -t overlay overlay \
            -o lowerdir="$disk/base",upperdir="$disk/layers/upper",workdir="$disk/layers/work" \
            "$disk/merged" || return 1
    fi

    # Mount virtual filesystems
    mql_mount_missing "$sudo_cmd" -t proc proc     "$disk/merged/proc" || return 1
    mql_mount_missing "$sudo_cmd" --bind /dev      "$disk/merged/dev" || return 1
    mql_mount_missing "$sudo_cmd" -t devpts devpts "$disk/merged/dev/pts" || return 1
    mql_mount_missing "$sudo_cmd" --bind /sys      "$disk/merged/sys" || return 1
    mql_mount_missing "$sudo_cmd" -t tmpfs tmpfs   "$disk/merged/run" || return 1
    mql_mount_missing "$sudo_cmd" --bind /dev/shm  "$disk/merged/dev/shm" || return 1

    # Bind workspace (project root) into chroot; build-spec.sh reads /workspace
    "$sudo_cmd" mkdir -p "$disk/merged/workspace" "$disk/merged/mnt/workspace" || return 1
    mql_mount_missing "$sudo_cmd" --bind "$(get_project_root)" "$disk/merged/workspace" || return 1
    mql_mount_missing "$sudo_cmd" --bind "$(get_project_root)" "$disk/merged/mnt/workspace" || return 1

    # Bind RPMS specifically at /mnt/repo for DNF5 local repo access
    # gpgcheck=0: no rpm-sign/gpg-sequoia in bootstrap phase yet
    local project_root
    project_root="$(get_project_root)"
    mkdir -p "$project_root/RPMS" "$project_root/BUILD" "$project_root/BUILDROOT" \
        "$project_root/SRPMS" || return 1
    "$sudo_cmd" mkdir -p "$disk/merged/mnt/repo" || return 1
    mql_mount_missing "$sudo_cmd" --bind "$project_root/RPMS" "$disk/merged/mnt/repo" || return 1

    # Ensure yum.repos.d exists in overlay and write local repo config

    # Bind snapshots directory for build snapshots
    # The snapshots are at the session root, not the disk path
    local session_root
    session_root="$(dirname "$(get_rootfs_path)")"
    mkdir -p "$session_root/snapshots" "$session_root/build/layers/upper" || return 1
    "$sudo_cmd" mkdir -p "$disk/merged/mnt/maquilinux/snapshots" || return 1
    mql_mount_missing "$sudo_cmd" --bind "$session_root/snapshots" "$disk/merged/mnt/maquilinux/snapshots" || return 1

    # Bind layers/upper for build snapshots (snapshot needs upper layer access)
    "$sudo_cmd" mkdir -p "$disk/merged/mnt/maquilinux/layers/upper" || return 1
    mql_mount_missing "$sudo_cmd" --bind "$session_root/build/layers/upper" "$disk/merged/mnt/maquilinux/layers/upper" || return 1
    source "$MQL_PROJECT_ROOT/lib/arch.sh" || return 1
    local arch repo_dir
    local -a repo_dirs=()
    while IFS= read -r arch; do
        repo_dir="$(arch_repo_dir "$arch")" || return 1
        repo_dirs+=("$repo_dir")
    done < <(arch_list)

    "$sudo_cmd" mkdir -p "$disk/merged/etc/yum.repos.d" || return 1
    for repo_dir in "${repo_dirs[@]}" noarch; do
        printf '[maquilinux-local-%s]\nname=Maqui Linux Local Repository\nbaseurl=file:///mnt/repo/%s\nenabled=1\ngpgcheck=0\nskip_if_unavailable=1\npriority=1\n\n' \
            "$repo_dir" "$repo_dir"
    done | "$sudo_cmd" tee "$disk/merged/etc/yum.repos.d/maquilinux-local.repo" > /dev/null || return 1

    log_ok "Overlay mounted at $disk/merged"
}

# mql_chroot_umount [disk_path]
# Lazy unmount in reverse order. Idempotent.
mql_chroot_umount() {
    local disk="${1:-$(get_rootfs_path)}"
    local sudo_cmd
    sudo_cmd="$(find_sudo)" || { log_error "sudo not found"; return 1; }

    log_step "Unmounting overlay at $disk/merged"

    # Unmount in reverse order (lazy -l to handle busy mounts)
    for mp in \
        "$disk/merged/mnt/repo" \
        "$disk/merged/mnt/workspace" \
        "$disk/merged/dev/shm" \
        "$disk/merged/dev/pts" \
        "$disk/merged/run" \
        "$disk/merged/sys" \
        "$disk/merged/proc" \
        "$disk/merged/dev" \
        "$disk/merged"
    do
        if mountpoint -q "$mp" 2>/dev/null; then
            "$sudo_cmd" umount -l "$mp" 2>/dev/null || true
        fi
    done

    log_ok "Overlay unmounted"
}

# ============================================================================
# Execute / Interactive
# ============================================================================

# mql_chroot_exec <cmd> [--preserve-env]
# Run a command inside the chroot. Returns command exit code. Does NOT exec.
# Note: no exec here -- must return for --both multi-arch support
mql_chroot_exec() {
    local cmd="$1"
    local preserve_env="${2:-false}"
    local disk
    disk="$(get_rootfs_path)"

    local sudo_cmd chroot_cmd
    sudo_cmd="$(find_sudo)"   || { log_error "sudo not found"; return 1; }
    chroot_cmd="$(find_chroot)" || { log_error "chroot not found"; return 1; }

    check_overlay "$disk" || return 1

    if [[ "$preserve_env" == "--preserve-env" ]] || [[ "$preserve_env" == "true" ]]; then
        if [[ $EUID -eq 0 ]]; then
            "$chroot_cmd" "$disk/merged" /bin/sh -c "$cmd"
        else
            "$sudo_cmd" "$chroot_cmd" "$disk/merged" /bin/sh -c "$cmd"
        fi
    else
        local env_prefix=(
            /usr/bin/env -i
            HOME=/root
            TERM="${TERM:-xterm}"
            LANG="${LANG:-en_US.UTF-8}"
            PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
        )
        if [[ $EUID -eq 0 ]]; then
            "$chroot_cmd" "$disk/merged" "${env_prefix[@]}" /bin/sh -c "$cmd"
        else
            "$sudo_cmd" "$chroot_cmd" "$disk/merged" "${env_prefix[@]}" /bin/sh -c "$cmd"
        fi
    fi
}

# mql_chroot_interactive
# Enter an interactive shell in the chroot.
mql_chroot_interactive() {
    local disk
    disk="$(get_rootfs_path)"

    local sudo_cmd chroot_cmd
    sudo_cmd="$(find_sudo)"    || { log_error "sudo not found"; return 1; }
    chroot_cmd="$(find_chroot)" || { log_error "chroot not found"; return 1; }

    check_overlay "$disk" || return 1

    log_step "Entering chroot at $disk/merged"
    log_info "Type 'exit' to leave"

    local env_prefix=(
        /usr/bin/env -i
        HOME=/root
        TERM="${TERM:-xterm}"
        LANG="${LANG:-en_US.UTF-8}"
        PS1="(maquilinux) \u:\w\$ "
        PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
    )

    if [[ $EUID -eq 0 ]]; then
        "$chroot_cmd" "$disk/merged" "${env_prefix[@]}" /bin/bash
    else
        "$sudo_cmd" "$chroot_cmd" "$disk/merged" "${env_prefix[@]}" /bin/bash
    fi
}

# ============================================================================
# Overlay State Management
# ============================================================================

# mql_chroot_reset [disk_path]
# Unmount overlay and clear upper/work layers (discard changes).
mql_chroot_reset() {
    local disk="${1:-$(get_rootfs_path)}"
    local sudo_cmd
    sudo_cmd="$(find_sudo)" || { log_error "sudo not found"; return 1; }

    log_warn "Resetting overlay — all uncommitted changes will be discarded"

    mql_chroot_umount "$disk"

    log_step "Clearing overlay layers"
    "$sudo_cmd" rm -rf "$disk/layers/upper/"* "$disk/layers/work/"* 2>/dev/null || true

    log_ok "Overlay reset complete"
}

# mql_chroot_persist <name> [disk_path]
# Archive current overlay upper layer as a named snapshot.
mql_chroot_persist() {
    local name="${1:-}"
    local disk="${2:-$(get_rootfs_path)}"

    if [[ -z "$name" ]]; then
        log_error "Usage: mql chroot --persist <name>"
        return 1
    fi

    local timestamp
    timestamp="$(date +%Y%m%d-%H%M%S)"
    local archive_dir="$disk/backup"
    local archive_file="$archive_dir/${name}-${timestamp}.tar.xz"

    mkdir -p "$archive_dir"

    log_step "Persisting overlay snapshot: $name"
    tar -cJf "$archive_file" -C "$disk/layers/upper" . 2>/dev/null

    log_ok "Snapshot saved: $archive_file"
}

# mql_chroot_promote [disk_path]
# Merge overlay upper into base (destructive, requires confirmation).
mql_chroot_promote() {
    local disk="${1:-$(get_rootfs_path)}"
    local sudo_cmd
    sudo_cmd="$(find_sudo)" || { log_error "sudo not found"; return 1; }

    log_warn "PROMOTE: Merge overlay into base rootfs — this is irreversible!"
    MQL_ROOTFS="$disk" "$MQL_PROJECT_ROOT/mql" backup snapshot create pre-promote || return 1

    if ! confirm "Proceed with promote?"; then
        log_info "Promote cancelled"
        return 1
    fi

    # Unmount first to ensure consistency
    mql_chroot_umount "$disk"

    log_step "Merging upper into base"
    "$sudo_cmd" rsync -a --inplace "$disk/layers/upper/" "$disk/base/" || return 1

    log_step "Clearing overlay layers"
    "$sudo_cmd" rm -rf "$disk/layers/upper/"* "$disk/layers/work/"* 2>/dev/null || true

    log_ok "Promote complete — base updated"
}

# ============================================================================
# CLI Dispatcher
# ============================================================================

# mql_chroot [options]
# Subcommand dispatcher for 'mql chroot'.
mql_chroot() {
    local subcmd="${1:-interactive}"
    shift || true

    case "$subcmd" in
        --exec)
            local cmd="${1:-}"
            if [[ -z "$cmd" ]]; then
                log_error "Usage: mql chroot --exec \"<command>\""
                return 1
            fi
            mql_chroot_exec "$cmd"
            ;;
        --mount)
            mql_chroot_mount "$@"
            ;;
        --umount|--unmount)
            mql_chroot_umount "$@"
            ;;
        --reset)
            mql_chroot_reset "$@"
            ;;
        --persist)
            mql_chroot_persist "${1:-}" "${2:-}"
            ;;
        --promote)
            mql_chroot_promote "$@"
            ;;
        --help|-h)
            echo "Usage: mql chroot [--exec CMD | --mount | --umount | --reset | --persist NAME | --promote]"
            echo ""
            echo "  (no args)          Enter interactive shell"
            echo "  --exec CMD         Run CMD inside chroot"
            echo "  --mount            Mount overlay + virtual filesystems"
            echo "  --umount           Lazy unmount all filesystems"
            echo "  --reset            Unmount and discard overlay changes"
            echo "  --persist NAME     Snapshot current overlay to backup/"
            echo "  --promote          Merge overlay into base (interactive confirm)"
            ;;
        *)
            # No recognized flag — enter interactive (pass arg back)
            mql_chroot_interactive
            ;;
    esac
}

# EOF
