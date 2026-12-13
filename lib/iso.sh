#!/usr/bin/env bash
# lib/iso.sh - Release artifact generation for Maqui Linux

set -euo pipefail

# Guard against multiple sourcing
if [[ -n "${MQL_ISO_SOURCED:-}" ]]; then
    return 0
fi
readonly MQL_ISO_SOURCED=1

# Load common functions
source "$MQL_PROJECT_ROOT/lib/common.sh"

# ============================================================================
# Release Functions
# ============================================================================

# mql_release_rootfs [target_dir]
# Generate rootfs from RPMs via dnf install inside chroot.
mql_release_rootfs() {
    local disk
    disk="$(get_rootfs_path)"

    source "$MQL_PROJECT_ROOT/lib/chroot.sh"
    source "$MQL_PROJECT_ROOT/lib/repo.sh"

    log_step "Generating rootfs from RPMs"

    # Update repo metadata first
    mql_repo_update

    # Install all packages from local repo into chroot
    mql_chroot_exec "dnf install -y --allowerasing /mnt/repo/x86_64/*.rpm" || {
        log_error "dnf install failed"
        return 1
    }

    # Enable boot services declared in images/services/<init>.list.
    source "$MQL_PROJECT_ROOT/lib/image-services.sh"
    if ! image_services_apply "$disk/merged"; then
        log_error "Failed to apply image boot services"
        return 1
    fi

    log_ok "Rootfs generation complete"
}

# mql_release_tarball
# Package base rootfs as a compressed tarball.
mql_release_tarball() {
    local disk
    disk="$(get_rootfs_path)"

    if [[ ! -d "$disk/base" ]]; then
        log_error "Base rootfs not found: $disk/base"
        return 1
    fi

    local timestamp
    timestamp="$(date +%Y%m%d)"
    local output="$MQL_PROJECT_ROOT/maquilinux-rootfs-${timestamp}.tar.xz"

    log_step "Creating rootfs tarball: $output"
    tar -cJf "$output" -C "$disk/base" .

    local size
    size="$(du -sh "$output" | cut -f1)"
    log_ok "Tarball created: $output ($size)"
}

# ============================================================================
# Compose-based live ISO
# ============================================================================

readonly MQL_COMPOSE_DIR=/var/tmp/maqui-compose
_ISO_MOUNTED=()

# iso_require_root
# The compose and ISO steps write root-owned trees and mount filesystems.
# MQL_RELEASE_ALLOW_NONROOT=1 lets the offline tests run without root.
iso_require_root() {
    if (( EUID != 0 )) && [[ "${MQL_RELEASE_ALLOW_NONROOT:-}" != 1 ]]; then
        log_error "mql release compose/iso must run as root (use: sudo mql release ...)"
        return 1
    fi
}

# iso_profile_packages <profile>
# Print the packages of images/profiles/<profile>.list, one per line. Comments
# and blank lines are skipped. Returns 2 for a missing profile, an unsafe
# profile name, a line with more than one word, or an empty profile.
iso_profile_packages() {
    local profile="${1:-}"
    local list="$MQL_PROJECT_ROOT/images/profiles/${profile}.list"
    local line count=0

    if [[ ! "$profile" =~ ^[A-Za-z0-9._-]+$ || "$profile" == . || "$profile" == .. || ! -f "$list" ]]; then
        log_error "Unknown profile: '${profile}' (no images/profiles/${profile}.list)"
        return 2
    fi

    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%%#*}"
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line%"${line##*[![:space:]]}"}"
        [[ -z "$line" ]] && continue
        if [[ ! "$line" =~ ^[A-Za-z0-9@._+:-]+$ ]]; then
            log_error "images/profiles/${profile}.list: one package or @group per line: '${line}'"
            return 2
        fi
        printf '%s\n' "$line"
        count=$((count + 1))
    done < "$list"

    if (( count == 0 )); then
        log_error "images/profiles/${profile}.list lists no packages"
        return 2
    fi
}

# iso_installroot_host <profile>
# The installroot of a profile as the host sees it.
iso_installroot_host() {
    printf '%s/merged%s/%s\n' "$(get_rootfs_path)" "$MQL_COMPOSE_DIR" "$1"
}

# _iso_chroot_exec <cmd> [args...]
# Run a shell command inside the build chroot. chroot is resolved from PATH.
_iso_chroot_exec() {
    local disk
    disk="$(get_rootfs_path)"
    check_overlay "$disk" || return 1
    chroot "$disk/merged" /usr/bin/env -i \
        HOME=/root TERM="${TERM:-xterm}" LANG="${LANG:-en_US.UTF-8}" \
        PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
        /bin/sh -c "$1" sh "${@:2}"
}

# _iso_overlay_place <installroot> <source> <relative path> [install mode]
# Put one overlay path into the installroot and print its record: "restore
# /path" when the installroot already had the path (the original is kept as
# <path>.maqui-live-orig), "rm /path" when the overlay created it.
_iso_overlay_place() {
    local root="$1" src="$2" rel="$3"
    local dest="$root/$rel" record

    mkdir -p "$(dirname "$dest")"
    if [[ -e "$dest" || -L "$dest" ]]; then
        mv -f -T "$dest" "$dest.maqui-live-orig"
        record="restore /$rel"
    else
        record="rm /$rel"
    fi

    cp -a "$src" "$dest"
    printf '%s\n' "$record"
}

# iso_live_overlay_apply <installroot>
# Copy images/live/rootfs over the installroot and write etc/maqui-live.files,
# the undo list the installer replays. The maqui-autorun init script itself
# belongs to the maqui-installer package; only its runlevel link is overlaid.
iso_live_overlay_apply() {
    local root="$1"
    local overlay="$MQL_PROJECT_ROOT/images/live/rootfs"
    local records="$root/etc/maqui-live.files"
    local rel record text=""

    if [[ ! -d "$overlay" ]]; then
        log_error "Live overlay source missing: images/live/rootfs"
        return 1
    fi

    rm -f "$records"
    while IFS= read -r -d '' rel; do
        record="$(_iso_overlay_place "$root" "$overlay/${rel#./}" "${rel#./}")" || return 1
        text+="$record"$'\n'
    done < <(cd "$overlay" && find . \( -type f -o -type l \) -print0 | sort -z)

    text+="rm /etc/maqui-live.files"$'\n'
    printf '%s' "$text" > "$records"
}

# mql_release_compose <profile>
# Install the packages of a profile into /var/tmp/maqui-compose/<profile> of
# the build chroot from the candidate repository, enable the image services
# and apply the live overlay.
mql_release_compose() {
    local profile="${1:-}"
    local list
    list="$(iso_profile_packages "$profile")" || return $?
    iso_require_root || return 1

    source "$MQL_PROJECT_ROOT/lib/arch.sh"
    source "$MQL_PROJECT_ROOT/lib/image-services.sh"

    local -a packages
    mapfile -t packages <<< "$list"

    local arch repo_dir
    read -r arch < <(arch_list)
    repo_dir="$(arch_repo_dir "$arch")"

    local installroot="$MQL_COMPOSE_DIR/$profile"
    local host_root
    host_root="$(iso_installroot_host "$profile")"

    local -a dnf=(
        dnf5 install -y
        "--installroot=$installroot"
        "--releasever=${MQL_RELEASEVER:-26.4}"
        "--repofrompath=candidate,/mnt/repo/$repo_dir"
        --repofrompath=candidate-noarch,/mnt/repo/noarch
        --repo=candidate --repo=candidate-noarch
        --setopt=install_weak_deps=False
    )
    local repo keys=""
    if [[ "${MQL_COMPOSE_UNSIGNED:-0}" == 1 ]]; then
        log_warn "MQL_COMPOSE_UNSIGNED=1: candidate packages are not signature-checked"
    else
        local keydir key
        keydir="$(get_rootfs_path)/merged/etc/pki/rpm-gpg"
        for key in "$keydir"/RPM-GPG-KEY-*; do
            [[ -f "$key" ]] && keys+="${keys:+,}file:///etc/pki/rpm-gpg/${key##*/}"
        done
        if [[ -z "$keys" ]]; then
            log_error "No public key in /etc/pki/rpm-gpg of the build chroot (install maquilinux-release or set MQL_COMPOSE_UNSIGNED=1)"
            return 1
        fi
    fi
    for repo in candidate candidate-noarch; do
        if [[ -n "$keys" ]]; then
            dnf+=("--setopt=$repo.gpgcheck=1" "--setopt=$repo.gpgkey=$keys")
        else
            dnf+=("--setopt=$repo.gpgcheck=0")
        fi
    done
    dnf+=("${packages[@]}")

    log_step "Composing profile $profile into $installroot"
    if ! _iso_chroot_exec 'rm -rf -- "$1" && shift && exec "$@"' "$installroot" "${dnf[@]}"; then
        log_error "dnf5 install failed for profile $profile"
        return 1
    fi

    if ! image_services_apply "$host_root"; then
        log_error "Failed to apply image boot services"
        return 1
    fi
    iso_live_overlay_apply "$host_root" || return 1

    log_ok "Composed $profile at $host_root"
}

# iso_volume_id <releasever>
# MAQUILINUX_<YYMM> from MAJOR.MINOR (26.4 -> MAQUILINUX_2604).
iso_volume_id() {
    local version="${1:-}"
    if [[ ! "$version" =~ ^([0-9]+)\.([0-9]+)$ ]]; then
        log_error "Cannot derive a volume ID from release version '${version}'"
        return 2
    fi
    printf 'MAQUILINUX_%02d%02d\n' "$((10#${BASH_REMATCH[1]}))" "$((10#${BASH_REMATCH[2]}))"
}

# iso_grub_cfg <volume ID> <version>
# The grub.cfg of the live ISO, on stdout.
iso_grub_cfg() {
    local volid="$1" version="$2"
    local args="root=live:CDLABEL=${volid} rd.live.image console=tty0 console=ttyS0,115200"

    cat <<CFG
serial --unit=0 --speed=115200
terminal_input console serial
terminal_output console serial
set timeout=5
set default=0

menuentry "Maqui Linux ${version} Live" {
  linux /boot/vmlinuz ${args}
  initrd /boot/initramfs.img
}

menuentry "Maqui Linux ${version} Live (safe graphics)" {
  linux /boot/vmlinuz ${args} nomodeset
  initrd /boot/initramfs.img
}

menuentry "Maqui Linux ${version} Live (debug)" {
  linux /boot/vmlinuz ${args} rd.debug rd.shell
  initrd /boot/initramfs.img
}
CFG
}

# iso_kernel_release <installroot>
# The single kernel release under usr/lib/modules; zero or several is an error.
iso_kernel_release() {
    local root="$1" dir
    local -a releases=()
    for dir in "$root"/usr/lib/modules/*; do
        [[ -d "$dir" ]] && releases+=("${dir##*/}")
    done
    if (( ${#releases[@]} != 1 )); then
        log_error "Expected exactly one kernel in $root/usr/lib/modules, found ${#releases[@]}"
        return 1
    fi
    printf '%s\n' "${releases[0]}"
}

_iso_virtual_mount() {
    local root="$1" fs
    for fs in dev proc sys; do
        mkdir -p "$root/$fs"
        mount --bind "/$fs" "$root/$fs" || return 1
        _ISO_MOUNTED+=("$root/$fs")
    done
}

_iso_virtual_umount() {
    local i
    for (( i = ${#_ISO_MOUNTED[@]} - 1; i >= 0; i-- )); do
        umount -l "${_ISO_MOUNTED[i]}" || true
    done
    _ISO_MOUNTED=()
}

# iso_run_dracut <installroot> <kernel release>
# Build the live initramfs inside the installroot with /dev /proc /sys bound.
# The bind mounts are removed on every exit path.
iso_run_dracut() {
    local root="$1" krel="$2" rc=0 chroot_bin
    chroot_bin="$(command -v chroot)"

    trap '_iso_virtual_umount' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    _iso_virtual_mount "$root" &&
        PATH="$PATH:/usr/sbin:/usr/bin:/sbin:/bin" "$chroot_bin" "$root" dracut --force --no-hostonly \
            --add "dmsquash-live livenet" --kver "$krel" /boot/initramfs-live.img || rc=$?
    _iso_virtual_umount
    trap - EXIT INT TERM
    return "$rc"
}

# iso_write_manifest <manifest> <iso> <arch> <profile> <signed exit>
iso_write_manifest() {
    local manifest="$1" iso="$2" arch="$3" profile="$4" signed_exit="$5"
    local em="$MQL_PROJECT_ROOT/scripts/evidence-manifest.sh"
    local revision
    revision="$(git -C "$MQL_PROJECT_ROOT" rev-parse HEAD)" || return 1

    "$em" init "$manifest" --kind build --stage R1 --role builder --arch "$arch" \
        --git-revision "$revision" || return 1
    "$em" add-input "$manifest" "$MQL_PROJECT_ROOT/images/profiles/${profile}.list" \
        --name "images/profiles/${profile}.list" || return 1
    "$em" add-artifact "$manifest" "$iso" || return 1
    "$em" add-check "$manifest" compose 0 --command "mql release compose $profile" || return 1
    "$em" add-check "$manifest" dracut 0 --command "dracut --no-hostonly --add dmsquash-live livenet" || return 1
    "$em" add-check "$manifest" squashfs 0 --command "mksquashfs -comp zstd" || return 1
    "$em" add-check "$manifest" mkrescue 0 --command "grub-mkrescue" || return 1
    "$em" add-check "$manifest" packages-signed "$signed_exit" \
        --command "dnf5 install with candidate gpgcheck" || return 1
    "$em" finalize "$manifest"
}

_iso_master() (
    local profile="$1" root="$2" krel="$3" iso_out="$4" volid="$5" releasever="$6"
    local merged stage_base stage mode inner pending=""
    local out_dir="${iso_out%/*}"
    merged="$(realpath -e -- "$(get_rootfs_path)/merged")" || return 1
    stage_base="$merged/var/tmp/maqui-iso"
    if [[ "$(realpath -e -- "$merged/var/tmp")" != "$merged/var/tmp" || -L "$stage_base" ]]; then
        log_error "Unsafe ISO staging path: $stage_base"
        return 1
    fi
    mkdir -p -m 0700 -- "$stage_base" || return 1
    mode="$(stat -c %a -- "$stage_base")" || return 1
    if [[ ! -O "$stage_base" ]] || (( 8#$mode & 022 )); then
        log_error "ISO staging directory must be owned by the caller and not writable by others: $stage_base"
        return 1
    fi

    stage="$(mktemp -d -- "$stage_base/build.XXXXXXXXXX")" || return 1
    trap 'rc=$?; rm -rf -- "$stage" || rc=1; if [[ -n "$pending" ]]; then rm -f -- "$pending" || rc=1; fi; exit "$rc"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    inner="${stage#"$merged"}"

    mkdir -p -- "$stage/tree/boot/grub" "$stage/tree/LiveOS" || return 1
    cp -- "$root/boot/vmlinuz-$krel" "$stage/tree/boot/vmlinuz" || return 1
    cp -- "$root/boot/initramfs-live.img" "$stage/tree/boot/initramfs.img" || return 1
    iso_grub_cfg "$volid" "$releasever" > "$stage/tree/boot/grub/grub.cfg" || return 1

    log_step "Compressing the installroot with mksquashfs (zstd)"
    if ! _iso_chroot_exec 'mksquashfs "$@"' "$MQL_COMPOSE_DIR/$profile" "$inner/tree/LiveOS/squashfs.img" \
            -comp zstd -Xcompression-level 15 -noappend; then
        log_error "mksquashfs failed"
        return 1
    fi

    log_step "Building ${iso_out##*/} with grub-mkrescue ($volid)"
    if ! _iso_chroot_exec 'grub-mkrescue "$@"' -o "$inner/image.iso" "$inner/tree" -- -volid "$volid" ||
        [[ ! -s "$stage/image.iso" ]]; then
        log_error "grub-mkrescue failed or produced no ISO"
        return 1
    fi

    mkdir -p -- "$out_dir" || return 1
    pending="$(mktemp -- "$out_dir/.${iso_out##*/}.XXXXXXXXXX")" || return 1
    mv -fT -- "$stage/image.iso" "$pending" || return 1
    mv -fT -- "$pending" "$iso_out" || return 1
    pending=""
)

# mql_release_iso [profile]
# Compose the profile (default live-console) and master it into a hybrid
# BIOS/UEFI live ISO under out/, with its sha256 and evidence manifest.
mql_release_iso() {
    local profile="${1:-live-console}"
    local releasever="${MQL_RELEASEVER:-26.4}"

    iso_profile_packages "$profile" > /dev/null || return $?
    iso_require_root || return 1

    local volid
    volid="$(iso_volume_id "$releasever")" || return $?
    if ! _iso_chroot_exec 'command -v mksquashfs && command -v grub-mkrescue && command -v xorriso && command -v mformat' >/dev/null; then
        log_error "Missing ISO tools in the build chroot: install squashfs-tools grub libisoburn mtools"
        return 1
    fi

    source "$MQL_PROJECT_ROOT/lib/arch.sh"
    local arch
    read -r arch < <(arch_list)

    mql_release_compose "$profile" || return $?

    local root krel
    root="$(iso_installroot_host "$profile")"
    krel="$(iso_kernel_release "$root")" || return 1
    if [[ ! -f "$root/boot/vmlinuz-$krel" ]]; then
        log_error "Kernel image missing: $root/boot/vmlinuz-$krel"
        return 1
    fi

    log_step "Generating the live initramfs with dracut ($krel)"
    iso_run_dracut "$root" "$krel" || { log_error "dracut failed"; return 1; }
    if [[ ! -f "$root/boot/initramfs-live.img" ]]; then
        log_error "dracut produced no /boot/initramfs-live.img"
        return 1
    fi

    local out_dir="$MQL_PROJECT_ROOT/out"
    local name="maquilinux-${releasever}-${profile}-${arch}.iso"
    local iso_out="$out_dir/$name"

    _iso_master "$profile" "$root" "$krel" "$iso_out" "$volid" "$releasever" || return 1

    (cd "$out_dir" && sha256sum "$name" > "$name.sha256") || return 1

    local signed_exit=0
    [[ "${MQL_COMPOSE_UNSIGNED:-0}" == 1 ]] && signed_exit=1
    iso_write_manifest "$iso_out.evidence.json" "$iso_out" "$arch" "$profile" "$signed_exit" ||
        { log_error "Evidence manifest failed"; return 1; }

    if (( EUID == 0 )) && [[ -n "${SUDO_UID:-}" ]]; then
        chown "$SUDO_UID:${SUDO_GID:-$SUDO_UID}" "$out_dir" "$iso_out" "$iso_out.sha256" "$iso_out.evidence.json"
    fi

    local size
    size="$(du -sh "$iso_out" | cut -f1)"
    log_ok "ISO created: $iso_out ($size)"
}

# ============================================================================
# CLI Dispatcher
# ============================================================================

mql_release() {
    local subcmd="${1:-}"
    shift || true

    case "$subcmd" in
        rootfs)
            mql_release_rootfs "$@"
            ;;
        tarball)
            mql_release_tarball "$@"
            ;;
        compose)
            mql_release_compose "$@"
            ;;
        iso)
            mql_release_iso "$@"
            ;;
        --help|-h|"")
            echo "Usage: mql release {rootfs|tarball|compose|iso}"
            echo ""
            echo "  rootfs   Generate rootfs from RPMs (dnf install in chroot)"
            echo "  tarball  Package base/ as maquilinux-rootfs-DATE.tar.xz"
            echo "  compose  Install images/profiles/<profile>.list into the build chroot"
            echo "  iso      Build the live ISO of a profile (default live-console)"
            return 1
            ;;
        *)
            log_error "Unknown release subcommand: $subcmd"
            return 1
            ;;
    esac
}

# EOF
