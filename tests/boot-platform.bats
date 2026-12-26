#!/usr/bin/env bats
# Boot platform contract for the installable image: GRUB for BIOS and UEFI,
# a kernel that boots both, and installonly handling of kernels.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    GRUB="$ROOT/packages/grub/grub.spec"
    LINUX="$ROOT/packages/linux/linux.spec"
    RELEASE="$ROOT/packages/maquilinux-release/maquilinux-release.spec"
}

KERNEL_SYMBOLS=(
    DEVTMPFS DEVTMPFS_MOUNT TMPFS EXT4_FS VIRTIO VIRTIO_PCI VIRTIO_BLK
    SCSI_VIRTIO VIRTIO_NET VIRTIO_CONSOLE VIRTIO_BALLOON ATA SATA_AHCI NET
    E1000 SERIAL_8250 SERIAL_8250_CONSOLE IA32_EMULATION OVERLAY_FS
    OVERLAY_FS_REDIRECT_DIR OVERLAY_FS_INDEX OVERLAY_FS_XINO_AUTO
    OVERLAY_FS_METACOPY SQUASHFS SQUASHFS_ZLIB SQUASHFS_LZ4 SQUASHFS_LZO
    SQUASHFS_XZ SQUASHFS_ZSTD SQUASHFS_EMBEDDED ISO9660_FS CDROM BLK_DEV_SR
    BLK_DEV_LOOP BLK_DEV_DM DM_BUFIO DM_SNAPSHOT DM_MIRROR
    EFI EFI_STUB EFI_PARTITION EFIVAR_FS BLK_DEV_NVME VFAT_FS FAT_DEFAULT_UTF8
    NLS_CODEPAGE_437 NLS_ISO8859_1 NLS_UTF8 BTRFS_FS BTRFS_FS_POSIX_ACL
    DM_CRYPT CRYPTO_XTS CRYPTO_AES_NI_INTEL ZRAM ZRAM_BACKEND_ZSTD
    ZRAM_DEF_COMP_ZSTD USB_XHCI_HCD USB_STORAGE USB_UAS HID_GENERIC USB_HID
    DRM DRM_SIMPLEDRM SYSFB_SIMPLEFB DRM_FBDEV_EMULATION FRAMEBUFFER_CONSOLE
)

first_changelog_entry() {
    awk '/^%changelog$/ { inside=1; next }
        inside && /^\* / { if (seen++) exit }
        inside { print }' "$1"
}

@test "grub builds the BIOS and UEFI platforms from separate build directories" {
    [ "$(grep -c '^[[:space:]]*\.\./configure' "$GRUB")" -eq 2 ]
    grep -q -- '--with-platform=pc' "$GRUB"
    grep -q -- '--with-platform=efi' "$GRUB"
    grep -q -- '--target=i386' "$GRUB"
    grep -q -- '--target=x86_64' "$GRUB"
    grep -q -- '--disable-efiemu' "$GRUB"
    [ "$(grep -c -- '--disable-werror' "$GRUB")" -eq 2 ]
    grep -q 'build-pc' "$GRUB"
    grep -q 'build-efi' "$GRUB"
}

@test "grub installs the EFI build first and ships both platform directories" {
    awk '/^%install/ { inside=1 }
        inside && /build-efi/ && !e { e=NR }
        inside && /build-pc/ && !p { p=NR }
        END { exit !(e && p && e < p) }' "$GRUB"
    awk '/^%files/ { f=1 } f' "$GRUB" | grep -qxF '/usr/lib/grub/i386-pc/'
    awk '/^%files/ { f=1 } f' "$GRUB" | grep -qxF '/usr/lib/grub/x86_64-efi/'
}

@test "grub adds no new Requires" {
    ! grep -q '^Requires:' "$GRUB"
}

@test "grub release matches its changelog" {
    local release
    release="$(sed -n 's/^Release:[[:space:]]*\([0-9]\+\)\.m264%{?dist}$/\1/p' "$GRUB")"
    [ "$release" -ge 3 ]
    [[ "$(first_changelog_entry "$GRUB")" == *"2.12-$release.m264"* ]]
}

@test "linux enables every required boot symbol" {
    local sym
    for sym in "${KERNEL_SYMBOLS[@]}"; do
        grep -qE "^[[:space:]]+--enable ${sym}( \\\\)?\$" "$LINUX" || {
            echo "missing --enable $sym"
            return 1
        }
    done
}

@test "linux verifies every required symbol is built in after olddefconfig" {
    local sym body
    body="$(awk '/^required_y=/ { f=1 } f { print } f && /\)/ { exit }' "$LINUX")"
    [ -n "$body" ]
    for sym in "${KERNEL_SYMBOLS[@]}"; do
        [[ " $(tr -s '[:space:]()\\' ' ' <<<"$body") " == *" $sym "* ]] || {
            echo "required_y lacks $sym"
            return 1
        }
    done
    grep -qF 'grep -q "^CONFIG_${s}=y" .config || { echo "missing CONFIG_$s"; exit 1; }' "$LINUX"
    awk '/make olddefconfig/ { o=NR } /^required_y=/ { r=NR } END { exit !(o && r && o < r) }' "$LINUX"
}

@test "linux regenerates initramfs and grub.cfg only on installed systems" {
    local post
    post="$(awk '/^%posttrans/ { f=1; next } /^%[a-z]+/ { f=0 } f' "$LINUX")"
    [[ "$post" == *'/etc/maqui-installed'* ]]
    [[ "$post" == *'/usr/lib/modules/'* ]]
    [[ "$post" == *'/boot/initramfs-$k.img'* ]]
    [[ "$post" == *'dracut --force --hostonly --kver "$k" /boot/initramfs-$k.img'* ]]
    [[ "$post" == *'[ -f /boot/grub/grub.cfg ] && grub-mkconfig -o /boot/grub/grub.cfg'* ]]
}

@test "linux refreshes grub.cfg after removal" {
    local postun
    postun="$(awk '/^%postun/ { f=1; next } /^%[a-z]+/ { f=0 } f' "$LINUX")"
    [[ "$postun" == *'[ -f /boot/grub/grub.cfg ] && grub-mkconfig -o /boot/grub/grub.cfg'* ]]
}

@test "linux releases 2.m264 with a matching changelog entry" {
    grep -qxE 'Release:[[:space:]]+2\.m264%\{\?dist\}' "$LINUX"
    [[ "$(first_changelog_entry "$LINUX")" == *'6.17.9-2.m264'* ]]
}

@test "release package ships the installonly drop-in for kernels" {
    grep -qF '/etc/dnf/libdnf5.conf.d/20-maqui-installonly.conf' "$RELEASE"
    awk '/^%files/ { f=1 } f' "$RELEASE" | grep -qxF '/etc/dnf/libdnf5.conf.d/20-maqui-installonly.conf'
    grep -qxE '\[main\]' "$RELEASE"
    grep -qxF 'installonlypkgs=linux' "$RELEASE"
    grep -qxF 'installonly_limit=3' "$RELEASE"
}

@test "release package is past 5.m264 and records the installonly drop-in in its changelog" {
    local release entry
    release="$(sed -n 's/^Release:[[:space:]]*\([0-9]\+\)\.m264%{?dist}$/\1/p' "$RELEASE")"
    [ "$release" -ge 5 ]
    entry="$(awk '/^%changelog$/ { inside=1; next }
        inside && /^\* / { print_entry = ($0 ~ /26\.4-5\.m264/) }
        inside && print_entry { print }' "$RELEASE")"
    [[ "$entry" == *'26.4-5.m264'* ]]
    [[ "$entry" == *'keeps the last three installed kernels'* ]]
}
