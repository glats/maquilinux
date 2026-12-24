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

# _iso_overlay_place <installroot> <source> <relative path> [preserve]
# Put one overlay path into the installroot and print its record: "restore
# /path" when the installroot already had the path (the original is kept as
# <path>.maqui-live-orig), "rm /path" when the overlay created it.
_iso_overlay_place() {
    local root="$1" src="$2" rel="$3" owner="${4:-root:root}"
    local dest="$root/$rel" record

    mkdir -p "$(dirname "$dest")"
    if [[ -e "$dest" || -L "$dest" ]]; then
        mv -f -T "$dest" "$dest.maqui-live-orig"
        record="restore /$rel"
    else
        record="rm /$rel"
    fi

    cp -a "$src" "$dest"
    if [[ "$owner" != preserve ]] && (( EUID == 0 )); then
        chown -h "$owner" "$dest"
    fi
    printf '%s\n' "$record"
}

# _iso_live_account_stage <installroot> <stage>
# Write the passwd, group, shadow and home entries of the unprivileged live
# account into <stage> for the overlay to place. The account has no password,
# no sudo and no wheel membership, and keeps any uid and gid it already had.
_iso_live_account_stage() {
    local root="$1" stage="$2"
    local passwd="$root/etc/passwd" group="$root/etc/group" shadow="$root/etc/shadow"
    local uid gid

    if [[ ! -f "$passwd" || ! -f "$group" || ! -f "$shadow" ]]; then
        log_error "live account needs /etc/passwd, /etc/group and /etc/shadow in the installroot"
        return 1
    fi

    uid="$(awk -F: '$1 == "live" { print $3 }' "$passwd")"
    gid="$(awk -F: '$1 == "live" { print $3 }' "$group")"
    uid="${uid:-1000}"
    gid="${gid:-1000}"
    while [[ -z "$(awk -F: '$1 == "live" { print $3 }' "$passwd")" ]] &&
        awk -F: -v id="$uid" '$3 == id { found = 1 } END { exit !found }' "$passwd"; do
        uid=$((uid + 1))
    done
    while [[ -z "$(awk -F: '$1 == "live" { print $3 }' "$group")" ]] &&
        awk -F: -v id="$gid" '$3 == id { found = 1 } END { exit !found }' "$group"; do
        gid=$((gid + 1))
    done

    install -d -m 0755 "$stage/etc" "$stage/home"
    install -d -m 0700 "$stage/home/live"
    install -d -m 0755 "$stage/home/live/Desktop"
    install -m 0755 "$MQL_PROJECT_ROOT/images/live-mate/rootfs/home/live/Desktop/install-maqui.desktop" \
        "$stage/home/live/Desktop/install-maqui.desktop"
    if (( EUID == 0 )); then
        chown "$uid:$gid" "$stage/home/live" "$stage/home/live/Desktop"
        chown -h "$uid:$gid" "$stage/home/live/Desktop/install-maqui.desktop"
    fi

    {
        awk -F: '$1 != "live"' "$passwd"
        printf 'live:x:%s:%s:Maqui Linux Live:/home/live:/bin/bash\n' "$uid" "$gid"
    } > "$stage/etc/passwd"
    {
        awk -F: '$1 != "live"' "$group"
        printf 'live:x:%s:\n' "$gid"
    } > "$stage/etc/group"
    {
        awk -F: '$1 != "live"' "$shadow"
        printf 'live::20800:0:99999:7:::\n'
    } > "$stage/etc/shadow"
    chmod 0644 "$stage/etc/passwd" "$stage/etc/group"
    chmod 0600 "$stage/etc/shadow"
}


# iso_live_overlay_apply <installroot> [profile]
# Copy the profile overlay over the installroot and write etc/maqui-live.files,
# the undo list the installer replays. Every profile uses the shared
# images/live/rootfs; images/<profile>/rootfs is layered on top of it when it
# exists, and a path present in both takes the profile version. live-console
# has no profile overlay, so its records are unchanged. The maqui-autorun init
# script itself belongs to the maqui-installer package; only its runlevel link
# is overlaid.
iso_live_overlay_apply() {
    local root="$1" profile="${2:-live-console}"
    local base="$MQL_PROJECT_ROOT/images/live/rootfs"
    local overlay="$MQL_PROJECT_ROOT/images/${profile}/rootfs"
    local records="$root/etc/maqui-live.files"
    local rel src text="" stage=""
    local -a sources=() ordered=()
    local -A chosen=()

    if [[ ! -d "$base" ]]; then
        log_error "Live overlay source missing: images/live/rootfs"
        return 1
    fi
    sources+=("$base")
    [[ -d "$overlay" ]] && sources+=("$overlay")
    if [[ "$profile" == live-mate ]]; then
        stage="$(mktemp -d)" || return 1
        if ! _iso_live_account_stage "$root" "$stage"; then
            rm -rf "$stage"
            return 1
        fi
        sources+=("$stage")
    fi

    for src in "${sources[@]}"; do
        while IFS= read -r -d '' rel; do
            chosen["${rel#./}"]="$src"
        done < <(cd "$src" && find . \( -type f -o -type l \) -a ! -path './home/live/*' -print0 | sort -z)
    done
    mapfile -t ordered < <(printf '%s\n' "${!chosen[@]}" | LC_ALL=C sort)

    rm -f "$records"
    for rel in "${ordered[@]}"; do
        text+="$(_iso_overlay_place "$root" "${chosen[$rel]}/$rel" "$rel")"$'\n' || return 1
    done

    if [[ -n "$stage" ]]; then
        text+="$(_iso_overlay_place "$root" "$stage/home/live" home/live preserve)"$'\n' || return 1
        rm -rf "$stage"
    fi

    if [[ "$profile" == live-mate && ( -L "$root/etc/runlevels/default/dhcpcd" || -e "$root/etc/runlevels/default/dhcpcd" ) ]]; then
        rm -f "$root/etc/runlevels/default/dhcpcd"
    fi

    text+="rm /etc/maqui-live.files"$'\n'
    printf '%s' "$text" > "$records"
}

iso_compose_base() {
    local profile="${1:-}"
    local list
    list="$(iso_profile_packages "$profile")" || return $?
    iso_require_root || return 1

    source "$MQL_PROJECT_ROOT/lib/arch.sh"
    source "$MQL_PROJECT_ROOT/lib/image-services.sh"

    local -a packages
    mapfile -t packages <<< "$list"

    local arch repo_dir partner partner_dir
    read -r arch < <(arch_list)
    repo_dir="$(arch_repo_dir "$arch")"
    partner="$(arch_multilib_partner "$arch")"

    local installroot="$MQL_COMPOSE_DIR/$profile"
    local host_root
    host_root="$(iso_installroot_host "$profile")"

    local -a dnf=(
        dnf5 install -y
        "--installroot=$installroot"
        "--releasever=${MQL_RELEASEVER:-26.4}"
        "--repofrompath=candidate,/mnt/repo/$repo_dir"
        "--repofrompath=candidate-noarch,/mnt/repo/noarch"
        --repo=candidate --repo=candidate-noarch
        --setopt=install_weak_deps=False
    )
    local -a repos=(candidate candidate-noarch)
    if [[ -n "$partner" ]]; then
        partner_dir="$(arch_repo_dir "$partner")"
        if [[ -d "$(get_rootfs_path)/merged/mnt/repo/$partner_dir" ]]; then
            dnf+=("--repofrompath=candidate-$partner,/mnt/repo/$partner_dir" "--repo=candidate-$partner")
            repos+=("candidate-$partner")
        fi
    fi
    local repo keys=""
    if [[ "${MQL_COMPOSE_UNSIGNED:-0}" == 1 ]]; then
        log_error "MQL_COMPOSE_UNSIGNED=1 is not allowed: signed RPMs required"
        return 1
    fi
    local keydir key
    keydir="$(get_rootfs_path)/merged/etc/pki/rpm-gpg"
    for key in "$keydir"/RPM-GPG-KEY-*; do
        [[ -f "$key" ]] && keys+="${keys:+,}file:///etc/pki/rpm-gpg/${key##*/}"
    done
    if [[ -z "$keys" ]]; then
        log_error "No public key in /etc/pki/rpm-gpg of the build chroot (install maquilinux-release)"
        return 1
    fi
    for repo in "${repos[@]}"; do
        dnf+=("--setopt=$repo.gpgcheck=1" "--setopt=$repo.gpgkey=$keys")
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

    if [[ "$profile" == live-mate ]]; then
        _iso_chroot_exec 'chroot "$1" sh -c "[ -x /usr/bin/glib-compile-schemas ] && [ -d /usr/share/glib-2.0/schemas ] && /usr/bin/glib-compile-schemas /usr/share/glib-2.0/schemas || :; [ -x /usr/bin/gdk-pixbuf-query-loaders ] && /usr/bin/gdk-pixbuf-query-loaders --update-cache || :; [ -x /usr/bin/update-mime-database ] && [ -d /usr/share/mime ] && /usr/bin/update-mime-database /usr/share/mime || :; [ -x /usr/bin/gtk-update-icon-cache ] && [ -d /usr/share/icons/hicolor ] && /usr/bin/gtk-update-icon-cache -f -t /usr/share/icons/hicolor || :; [ -x /usr/bin/fc-cache ] && /usr/bin/fc-cache -f || :"' "$installroot" || true
    fi

    log_ok "Composed $profile at $host_root"
}

mql_release_compose() {
    local profile="${1:-}"
    iso_compose_base "$profile" || return $?

    local host_root
    host_root="$(iso_installroot_host "$profile")"
    iso_live_overlay_apply "$host_root" "$profile" || return 1
}

mql_release_rootfs_console() {
    local profile=live-console
    local releasever="${MQL_RELEASEVER:-26.4}"
    local out_dir="${MQL_OUT_DIR:-$MQL_PROJECT_ROOT/out}"
    local installroot host_root
    installroot="$MQL_COMPOSE_DIR/$profile"
    host_root="$(iso_installroot_host "$profile")"

    if [[ -e "$host_root" || -L "$host_root" ]]; then
        log_error "Installroot must be empty: $host_root"
        return 1
    fi

    source "$MQL_PROJECT_ROOT/lib/arch.sh"
    local arch
    read -r arch < <(arch_list)
    local name="maquilinux-${releasever}-rootfs-${arch}.tar.xz"
    local archive="$out_dir/$name"
    local checksum="$archive.sha256"
    local manifest="$archive.evidence.json"
    if [[ -e "$archive" || -L "$archive" || -e "$checksum" || -L "$checksum" || -e "$manifest" || -L "$manifest" ]]; then
        log_error "Output path already exists: $archive"
        return 1
    fi

    iso_compose_base "$profile" || return $?
    host_root="$(iso_installroot_host "$profile")"

    mkdir -p -- "$out_dir" || return 1
    local pending
    pending="$(mktemp -- "$out_dir/.${name}.XXXXXXXXXX")" || return 1

    log_step "Packing console rootfs: $archive"
    if ! tar -cJf "$pending" --numeric-owner --xattrs --acls -C "$host_root" .; then
        rm -f -- "$pending"
        log_error "Failed to pack rootfs"
        return 1
    fi
    mv -fT -- "$pending" "$archive" || { rm -f -- "$pending"; return 1; }

    (cd "$out_dir" && sha256sum "$name" > "$name.sha256") || return 1
    local signed_exit=0
    iso_write_manifest "$manifest" "$archive" "$arch" "$profile" "$signed_exit" rootfs ||
        { log_error "Evidence manifest failed"; return 1; }

    if (( EUID == 0 )) && [[ -n "${SUDO_UID:-}" ]]; then
        chown "$SUDO_UID:${SUDO_GID:-$SUDO_UID}" "$out_dir" "$archive" "$checksum" "$manifest"
    fi
    log_ok "Rootfs console created: $archive"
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
            --add dmsquash-live --kver "$krel" /boot/initramfs-live.img || rc=$?
    _iso_virtual_umount
    trap - EXIT INT TERM
    return "$rc"
}

# iso_write_manifest <manifest> <artifact> <arch> <profile> <signed exit> [kind]
iso_write_manifest() {
    local manifest="$1" iso="$2" arch="$3" profile="$4" signed_exit="$5" kind="${6:-iso}"
    local em="$MQL_PROJECT_ROOT/scripts/evidence-manifest.sh"
    local revision
    revision="$(git -C "$MQL_PROJECT_ROOT" rev-parse HEAD)" || return 1

    "$em" init "$manifest" --kind build --stage R1 --role builder --arch "$arch" \
        --git-revision "$revision" || return 1
    "$em" add-input "$manifest" "$MQL_PROJECT_ROOT/images/profiles/${profile}.list" \
        --name "images/profiles/${profile}.list" || return 1
    "$em" add-artifact "$manifest" "$iso" || return 1
    "$em" add-check "$manifest" compose 0 --command "mql release compose $profile" || return 1
    if [[ "$kind" == rootfs ]]; then
        "$em" add-check "$manifest" tar 0 --command "tar -cJf --numeric-owner --xattrs --acls" || return 1
    else
        "$em" add-check "$manifest" dracut 0 --command "dracut --no-hostonly --add dmsquash-live" || return 1
        "$em" add-check "$manifest" squashfs 0 --command "mksquashfs -comp zstd" || return 1
        "$em" add-check "$manifest" mkrescue 0 --command "grub-mkrescue" || return 1
    fi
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
    mkdir -p -- "$stage_base" || return 1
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
    if ! _iso_chroot_exec 'grub-mkrescue "$@"' --fonts= -o "$inner/image.iso" "$inner/tree" -- -volid "$volid" ||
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
        rootfs-console)
            mql_release_rootfs_console "$@"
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
            echo "Usage: mql release {rootfs|rootfs-console|tarball|compose|iso}"
            echo ""
            echo "  rootfs   Generate rootfs from RPMs (dnf install in chroot)"
            echo "  rootfs-console  Package a console rootfs before live overlay"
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
