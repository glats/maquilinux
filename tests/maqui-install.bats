#!/usr/bin/env bats
# Tests for packages/maqui-installer/sources/maqui-install. Every external command is a PATH stub that
# logs its argv (tests/fixtures/installer/stub); no real device, mount or key
# material is ever touched.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    INSTALL="$ROOT/packages/maqui-installer/sources/maqui-install"
    FIX="$BATS_TEST_DIRNAME/fixtures/installer"
    T="$BATS_TEST_TMPDIR"

    STUBS="$T/bin"
    mkdir -p "$STUBS"
    for c in lsblk findmnt id mountpoint getent blkid openssl sfdisk partx udevadm \
        wipefs mkfs.vfat mkfs.ext4 mkfs.btrfs btrfs cryptsetup mount umount \
        unsquashfs chroot dracut grub-install grub-mkconfig sync poweroff \
        chpasswd useradd rc-update; do
        install -m 0755 "$FIX/stub" "$STUBS/$c"
    done
    export PATH="$STUBS:$PATH"

    export STUB_LOG="$T/stub.log"
    : >"$STUB_LOG"
    export LSBLK_FIXTURE="$FIX/lsblk-system.txt"
    export FINDMNT_SOURCE=/dev/sdb1

    export MAQUI_SYSFS_ROOT="$T/sys"
    export MAQUI_LIVE_MOUNT="$T/live"
    export MAQUI_TARGET="$T/target"
    export MAQUI_PROC_CMDLINE="$T/cmdline"
    export MAQUI_SOURCE_ROOT="$T/src"
    mkdir -p "$MAQUI_SYSFS_ROOT" "$MAQUI_LIVE_MOUNT/LiveOS" "$MAQUI_SOURCE_ROOT/usr/bin"
    : >"$MAQUI_LIVE_MOUNT/LiveOS/squashfs.img"
    echo "quiet" >"$MAQUI_PROC_CMDLINE"
    install -m 0755 /dev/null "$MAQUI_SOURCE_ROOT/usr/bin/flatpak"

    CFG="$T/install.conf"
}

cfg() {
    printf '%s\n' "$@" >"$CFG"
}

# plain unattended config for $1 (default /dev/sda); extra lines follow
cfg_disk() {
    local d=${1:-/dev/sda}
    shift || true
    cfg "DISK=$d" "YES_WIPE=$d" "$@"
}

dry() {
    run bash "$INSTALL" --dry-run --config "$CFG"
}

@test "script is executable bash with strict mode" {
    [ -x "$INSTALL" ]
    head -n1 "$INSTALL" | grep -q 'bash'
    grep -q '^set -euo pipefail$' "$INSTALL"
}

@test "refuses the disk that holds the live medium (3)" {
    cfg_disk /dev/sdb
    run bash "$INSTALL" --config "$CFG"
    [ "$status" -eq 3 ]
    [ ! -s "$STUB_LOG" ]
}

@test "refuses the live disk even when the source is a partition by findmnt" {
    cfg_disk /dev/sdb
    FINDMNT_SOURCE='/dev/sdb1[/LiveOS]' run bash "$INSTALL" --dry-run --config "$CFG"
    [ "$status" -eq 3 ]
}

@test "refuses a disk with a mounted partition (3)" {
    cfg_disk /dev/sdd
    run bash "$INSTALL" --config "$CFG"
    [ "$status" -eq 3 ]
    [ ! -s "$STUB_LOG" ]
}

@test "refuses a disk smaller than 8 GiB (3)" {
    cfg_disk /dev/sdc
    run bash "$INSTALL" --config "$CFG"
    [ "$status" -eq 3 ]
    [ ! -s "$STUB_LOG" ]
}

@test "refuses a read-only disk (3)" {
    cfg_disk /dev/sde
    run bash "$INSTALL" --config "$CFG"
    [ "$status" -eq 3 ]
}

@test "refuses a device that is not a disk (3)" {
    cfg_disk /dev/sr0
    run bash "$INSTALL" --config "$CFG"
    [ "$status" -eq 3 ]
    cfg_disk /dev/sda1
    run bash "$INSTALL" --config "$CFG"
    [ "$status" -eq 3 ]
}

@test "unattended mode without matching YES_WIPE refuses (3)" {
    cfg "DISK=/dev/sda"
    run bash "$INSTALL" --config "$CFG"
    [ "$status" -eq 3 ]
    cfg "DISK=/dev/sda" "YES_WIPE=/dev/sdz"
    run bash "$INSTALL" --config "$CFG"
    [ "$status" -eq 3 ]
    [ ! -s "$STUB_LOG" ]
}

@test "dry-run executes no mutating command and prints the plan" {
    cfg_disk /dev/sda
    dry
    [ "$status" -eq 0 ]
    [ ! -s "$STUB_LOG" ]
    [[ "$output" == *"DRY: sfdisk"* ]]
    [[ "$output" == *"DRY: mkfs.vfat -F 32 -n MAQUI_ESP /dev/sda2"* ]]
    [[ "$output" == *"DRY: mkfs.ext4 -F -L MAQUI_ROOT /dev/sda3"* ]]
    [[ "$output" == *"DRY: unsquashfs -f -d $MAQUI_TARGET $MAQUI_LIVE_MOUNT/LiveOS/squashfs.img"* ]]
    [[ "$output" == *"DRY: chroot $MAQUI_TARGET grub-mkconfig -o /boot/grub/grub.cfg"* ]]
    [ ! -e "$MAQUI_TARGET" ]
}

@test "nvme disks use the p-suffix for partitions" {
    cfg_disk /dev/nvme0n1
    dry
    [ "$status" -eq 0 ]
    [[ "$output" == *"DRY: mkfs.vfat -F 32 -n MAQUI_ESP /dev/nvme0n1p2"* ]]
    [[ "$output" == *"DRY: mkfs.ext4 -F -L MAQUI_ROOT /dev/nvme0n1p3"* ]]
    [[ "$output" != *"/dev/nvme0n13"* ]]
}

@test "plain layout has three partitions, with the specified GUIDs" {
    cfg_disk /dev/sda
    dry
    [ "$status" -eq 0 ]
    [ "$(grep -c 'DRY-IN:.*type=' <<<"$output")" -eq 3 ]
    [[ "$output" == *"21686148-6449-6E6F-744E-656564454649"* ]]
    [[ "$output" == *"C12A7328-F81F-11D2-BA4B-00A0C93EC93B"* ]]
    [[ "$output" == *"4F68BCE3-E8CD-4DB1-96E7-FBCAF984B709"* ]]
    [[ "$output" != *"cryptsetup"* ]]
}

@test "LUKS layout has four partitions and formats and opens maqui-root" {
    : >"$T/pass"
    cfg_disk /dev/sda "ENCRYPT=yes" "LUKS_PASSPHRASE_FILE=$T/pass"
    dry
    [ "$status" -eq 0 ]
    [ "$(grep -c 'DRY-IN:.*type=' <<<"$output")" -eq 4 ]
    [[ "$output" == *"DRY: mkfs.ext4 -F -L MAQUI_BOOT /dev/sda3"* ]]
    [[ "$output" == *"DRY: cryptsetup luksFormat --type luks2 --batch-mode --key-file $T/pass /dev/sda4"* ]]
    [[ "$output" == *"/dev/sda4 maqui-root"* ]]
    [[ "$output" == *"DRY: mkfs.ext4 -F -L MAQUI_ROOT /dev/mapper/maqui-root"* ]]
    [[ "$output" == *"--add crypt"* ]]
}

@test "ENCRYPT=yes without a readable passphrase file is a config error (2)" {
    cfg_disk /dev/sda "ENCRYPT=yes"
    dry
    [ "$status" -eq 2 ]
    cfg_disk /dev/sda "ENCRYPT=yes" "LUKS_PASSPHRASE_FILE=$T/missing"
    dry
    [ "$status" -eq 2 ]
}

@test "btrfs creates four subvolumes and mounts with zstd" {
    cfg_disk /dev/sda "FS=btrfs"
    dry
    [ "$status" -eq 0 ]
    [ "$(grep -c 'DRY: btrfs subvolume create' <<<"$output")" -eq 4 ]
    for sv in @ @home @var_log @snapshots; do
        [[ "$output" == *"btrfs subvolume create $MAQUI_TARGET/$sv"* ]]
    done
    [[ "$output" == *"DRY: mkfs.btrfs -f -L MAQUI_ROOT /dev/sda3"* ]]
    [[ "$output" == *"compress=zstd:1,noatime,subvol=@snapshots"* ]]
    [[ "$output" == *"--add btrfs"* ]]
}

@test "unknown config key is a config error (2)" {
    cfg_disk /dev/sda "BOGUS=1"
    dry
    [ "$status" -eq 2 ]
    [[ "$output" == *"BOGUS"* ]]
}

@test "invalid values and missing DISK are config errors (2)" {
    cfg_disk /dev/sda "FS=xfs"
    dry
    [ "$status" -eq 2 ]
    cfg "FS=ext4"
    dry
    [ "$status" -eq 2 ]
    cfg_disk /dev/sda "FIRMWARE=ppc"
    dry
    [ "$status" -eq 2 ]
    cfg_disk /dev/sda "ZRAM=maybe"
    dry
    [ "$status" -eq 2 ]
    cfg_disk /dev/sda "HOSTNAME=bad host"
    dry
    [ "$status" -eq 2 ]
}

@test "config parser strips quotes, skips comments and never sources" {
    cfg "# comment" "" "DISK=\"/dev/sda\"" "YES_WIPE=/dev/sda" \
        "HOSTNAME=\"box\"" "ROOT_PASSWORD_HASH=\$6\$salt\$h\$(>$T/pwned)"
    dry
    [ "$status" -eq 0 ]
    [ ! -e "$T/pwned" ]
    [[ "$output" == *"hostname=box"* ]]
}

@test "missing config file is a usage error (2)" {
    run bash "$INSTALL" --config "$T/nope.conf"
    [ "$status" -eq 2 ]
    run bash "$INSTALL" --bogus-flag
    [ "$status" -eq 2 ]
}

@test "firmware auto-detects through MAQUI_SYSFS_ROOT" {
    cfg_disk /dev/sda
    dry
    [ "$status" -eq 0 ]
    [[ "$output" == *"grub-install --target=i386-pc /dev/sda"* ]]
    [[ "$output" != *"x86_64-efi"* ]]

    mkdir -p "$MAQUI_SYSFS_ROOT/firmware/efi"
    dry
    [ "$status" -eq 0 ]
    [[ "$output" == *"grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=maqui"* ]]
    [[ "$output" == *"grub-install --target=x86_64-efi --efi-directory=/boot/efi --removable"* ]]
    [[ "$output" != *"i386-pc"* ]]
    [[ "$output" == *"efivarfs"* ]]
}

@test "FIRMWARE=bios overrides an EFI sysfs" {
    mkdir -p "$MAQUI_SYSFS_ROOT/firmware/efi"
    cfg_disk /dev/sda "FIRMWARE=bios"
    dry
    [ "$status" -eq 0 ]
    [[ "$output" == *"i386-pc"* ]]
}

@test "FLATPAK=yes is refused (2) when flatpak is absent from the target" {
    rm "$MAQUI_SOURCE_ROOT/usr/bin/flatpak"
    cfg_disk /dev/sda "FLATPAK=yes"
    dry
    [ "$status" -eq 2 ]
    [[ "$output" == *"flatpak"* ]]
}

@test "FLATPAK=yes adds flathub in the target when flatpak is present" {
    cfg_disk /dev/sda "FLATPAK=yes"
    dry
    [ "$status" -eq 0 ]
    [[ "$output" == *"flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo"* ]]
}

@test "a missing squashfs image fails with 1 before touching the disk" {
    rm "$MAQUI_LIVE_MOUNT/LiveOS/squashfs.img"
    cfg_disk /dev/sda
    run bash "$INSTALL" --config "$CFG"
    [ "$status" -eq 1 ]
    [ ! -s "$STUB_LOG" ]
}

@test "service, serial console, user and probe options reach the plan" {
    cfg_disk /dev/sda "SSHD=yes" "NTP=no" "ZRAM=no" "SERIAL_CONSOLE=yes" \
        "USER_NAME=alice" "USER_PASSWORD_HASH=\$6\$s\$h" "PROBE_SCRIPT=$T/probe.sh" "POWEROFF=yes"
    : >"$T/probe.sh"
    dry
    [ "$status" -eq 0 ]
    [[ "$output" == *"rc-update add sshd default"* ]]
    [[ "$output" != *"chronyd"* ]]
    [[ "$output" != *"maqui-zram"* ]]
    [[ "$output" == *"useradd -m -s /bin/bash -G wheel,audio,video alice"* ]]
    [[ "$output" == *"90-maqui-probe.start"* ]]
    [[ "$output" == *"rc-update add local default"* ]]
    [[ "$output" == *"DRY: poweroff"* ]]
}

@test "plan output never contains password hashes" {
    cfg_disk /dev/sda "ROOT_PASSWORD_HASH=\$6\$salt\$SECRETROOTHASH" "USER_NAME=bob" \
        "USER_PASSWORD_HASH=\$6\$salt\$SECRETUSERHASH"
    dry
    [ "$status" -eq 0 ]
    [[ "$output" != *"SECRETROOTHASH"* ]]
    [[ "$output" != *"SECRETUSERHASH"* ]]
}

@test "strip-live-files deletes rm entries and restores originals" {
    R="$T/tree"
    mkdir -p "$R/etc/conf.d" "$R/etc/init.d"
    echo live >"$R/etc/conf.d/agetty.tty1"
    echo orig >"$R/etc/conf.d/agetty.tty1.maqui-live-orig"
    echo live >"$R/etc/motd"
    printf '%s\n' "# generated" "restore /etc/conf.d/agetty.tty1" "rm /etc/motd" \
        "rm /etc/missing-already" "rm /etc/maqui-live.files" >"$R/etc/maqui-live.files"
    run bash "$INSTALL" --strip-live-files --root "$R"
    [ "$status" -eq 0 ]
    [ "$(cat "$R/etc/conf.d/agetty.tty1")" = orig ]
    [ ! -e "$R/etc/conf.d/agetty.tty1.maqui-live-orig" ]
    [ ! -e "$R/etc/motd" ]
    [ ! -e "$R/etc/maqui-live.files" ]
}

@test "strip-live-files refuses path traversal and requires --root" {
    R="$T/tree"
    mkdir -p "$R/etc"
    echo keep >"$T/outside"
    printf '%s\n' "rm /../outside" >"$R/etc/maqui-live.files"
    run bash "$INSTALL" --strip-live-files --root "$R"
    [ "$status" -eq 1 ]
    [ -e "$T/outside" ]
    run bash "$INSTALL" --strip-live-files
    [ "$status" -eq 2 ]
}

@test "strip-live-files honours --dry-run" {
    R="$T/tree"
    mkdir -p "$R/etc"
    echo live >"$R/etc/motd"
    printf '%s\n' "rm /etc/motd" >"$R/etc/maqui-live.files"
    run bash "$INSTALL" --dry-run --strip-live-files --root "$R"
    [ "$status" -eq 0 ]
    [[ "$output" == *"DRY: rm -rf $R/etc/motd"* ]]
    [ -e "$R/etc/motd" ]
}

@test "full stubbed install runs the steps in order and writes target files" {
    mkdir -p "$MAQUI_SYSFS_ROOT/firmware/efi"
    cfg_disk /dev/sda "HOSTNAME=boxy" "TIMEZONE=Europe/Madrid" "KEYMAP=es" "LANG=en_US.UTF-8" \
        "ROOT_PASSWORD_HASH=\$6\$salt\$SECRETROOTHASH" "USER_NAME=alice" \
        "USER_PASSWORD_HASH=\$6\$salt\$SECRETUSERHASH" "SERIAL_CONSOLE=yes" "POWEROFF=yes"
    run bash "$INSTALL" --config "$CFG"
    [ "$status" -eq 0 ]

    lineof() { grep -n "$1" "$STUB_LOG" | head -n1 | cut -d: -f1; }
    [ "$(lineof '^sfdisk ')" -lt "$(lineof '^mkfs.ext4 ')" ]
    [ "$(lineof '^mkfs.ext4 ')" -lt "$(lineof '^unsquashfs ')" ]
    [ "$(lineof '^unsquashfs ')" -lt "$(lineof 'dracut ')" ]
    [ "$(lineof 'dracut ')" -lt "$(lineof 'grub-install ')" ]
    [ "$(lineof 'grub-install ')" -lt "$(lineof 'grub-mkconfig ')" ]
    [ "$(lineof 'grub-mkconfig ')" -lt "$(lineof '^poweroff')" ]
    grep -q '^partx -u /dev/sda$' "$STUB_LOG"
    grep -q "dracut --force --hostonly --kver 6.12.1 /boot/initramfs-6.12.1.img" "$STUB_LOG"
    grep -q "chpasswd -e" "$STUB_LOG"
    grep -q "useradd -m -s /bin/bash -G wheel,audio,video alice" "$STUB_LOG"
    ! grep -q 'SECRET' "$STUB_LOG"
    ! grep -q 'SECRET' <<<"$output"

    T2="$MAQUI_TARGET"
    grep -q 'UUID=0000-STUB-UUID / ext4' "$T2/etc/fstab"
    grep -q 'UUID=0000-STUB-UUID /boot/efi vfat' "$T2/etc/fstab"
    [ "$(cat "$T2/etc/hostname")" = boxy ]
    grep -qx 'hostname="boxy"' "$T2/etc/conf.d/hostname"
    grep -qx 'keymap="es"' "$T2/etc/conf.d/keymaps"
    [ "$(readlink "$T2/etc/localtime")" = /usr/share/zoneinfo/Europe/Madrid ]
    grep -qx 'LANG=en_US.UTF-8' "$T2/etc/locale.conf"
    grep -q 'LANG' "$T2/etc/profile.d/maqui-locale.sh"
    grep -qx 'GRUB_TIMEOUT=5' "$T2/etc/default/grub"
    grep -qx 'GRUB_DISTRIBUTOR="Maqui Linux"' "$T2/etc/default/grub"
    grep -qx 'GRUB_DISABLE_OS_PROBER=true' "$T2/etc/default/grub"
    grep -qx 'GRUB_CMDLINE_LINUX="console=tty0 console=ttyS0,115200"' "$T2/etc/default/grub"
    grep -qx 'GRUB_TERMINAL="console serial"' "$T2/etc/default/grub"
    [ -s "$T2/etc/maqui-installed" ]
    [ ! -e "$T2/etc/maqui-live.files" ]
}

@test "packaged dracut defaults allow a host-only initramfs after UEFI ext4 install" {
    local spec="$ROOT/packages/dracut/dracut.spec"
    export STUB_DRACUT_CONF="$T/maquilinux.conf"
    awk '
        /\/etc\/dracut\.conf\.d\/maquilinux\.conf << / { copying=1; next }
        copying && /^EOF$/ { exit }
        copying { print }
    ' "$spec" >"$STUB_DRACUT_CONF"
    [ -s "$STUB_DRACUT_CONF" ]

    mkdir -p "$MAQUI_SYSFS_ROOT/firmware/efi"
    cfg_disk /dev/sda
    run bash "$INSTALL" --config "$CFG"
    [ "$status" -eq 0 ]
    grep -q 'dracut .*--hostonly' "$STUB_LOG"
}

@test "full stubbed LUKS+btrfs install writes crypttab, subvol fstab and luks cmdline" {
    : >"$T/pass"
    cfg_disk /dev/sda "ENCRYPT=yes" "LUKS_PASSPHRASE_FILE=$T/pass" "FS=btrfs"
    run bash "$INSTALL" --config "$CFG"
    [ "$status" -eq 0 ]
    grep -qx 'maqui-root UUID=0000-STUB-UUID none luks' "$MAQUI_TARGET/etc/crypttab"
    grep -q 'subvol=@home' "$MAQUI_TARGET/etc/fstab"
    grep -q 'subvol=@var_log' "$MAQUI_TARGET/etc/fstab"
    grep -q ' /.snapshots btrfs .*subvol=@snapshots' "$MAQUI_TARGET/etc/fstab"
    grep -qx 'GRUB_CMDLINE_LINUX="rd.luks.uuid=0000-STUB-UUID"' "$MAQUI_TARGET/etc/default/grub"
    grep -q 'dracut --force --hostonly --add crypt --add btrfs --kver 6.12.1' "$STUB_LOG"
    grep -q '^cryptsetup close maqui-root$' "$STUB_LOG"
}

@test "rescue --exec mounts by label and runs the command in the chroot" {
    run bash "$INSTALL" --dry-run --rescue --disk /dev/sda --exec 'rm /boot/grub/grub.cfg'
    [ "$status" -eq 0 ]
    [ ! -s "$STUB_LOG" ]
    [[ "$output" == *"LABEL=MAQUI_ROOT $MAQUI_TARGET"* ]]
    [[ "$output" == *"LABEL=MAQUI_ESP $MAQUI_TARGET/boot/efi"* ]]
    [[ "$output" == *"chroot $MAQUI_TARGET /bin/bash -c rm /boot/grub/grub.cfg"* ]]
    [[ "$output" != *"cryptsetup open"* ]]
}

@test "rescue unlocks a LUKS disk and reinstalls the bootloader" {
    : >"$T/pass"
    cfg "LUKS_PASSPHRASE_FILE=$T/pass"
    BLKID_P4_TYPE=crypto_LUKS run bash "$INSTALL" --dry-run --rescue --disk /dev/sda \
        --config "$CFG" --reinstall-bootloader
    [ "$status" -eq 0 ]
    [[ "$output" == *"cryptsetup open --type luks2 --key-file $T/pass /dev/sda4 maqui-root"* ]]
    [[ "$output" == *"LABEL=MAQUI_BOOT $MAQUI_TARGET/boot"* ]]
    [[ "$output" == *"grub-install --target=i386-pc /dev/sda"* ]]
    [[ "$output" == *"grub-mkconfig -o /boot/grub/grub.cfg"* ]]
    [[ "$output" != *"dracut"* ]]
}

@test "rescue mounts a btrfs root with subvol=@" {
    BLKID_ROOT_TYPE=btrfs run bash "$INSTALL" --dry-run --rescue --disk /dev/sda --exec true
    [ "$status" -eq 0 ]
    [[ "$output" == *"subvol=@"* ]]
}

@test "rescue without --disk is a usage error (2)" {
    run bash "$INSTALL" --rescue --exec true
    [ "$status" -eq 2 ]
}

@test "interactive mode offers only eligible disks and installs the chosen one" {
    run bash -c "printf '%s\n' 2 '' '' '' '' '' '' '' rootpw rootpw '' /dev/nvme0n1 | bash '$INSTALL' --dry-run 2>&1"
    [ "$status" -eq 0 ]
    [[ "$output" == *"/dev/sda"* ]]
    [[ "$output" == *"/dev/vda"* ]]
    [[ "$output" != *"/dev/sdb"* ]]
    [[ "$output" != *"/dev/sdc"* ]]
    [[ "$output" != *"/dev/sdd"* ]]
    [[ "$output" != *"/dev/sde"* ]]
    [[ "$output" == *"DRY: mkfs.vfat -F 32 -n MAQUI_ESP /dev/nvme0n1p2"* ]]
    [ ! -s "$STUB_LOG" ]
}

@test "interactive mode refuses when the confirmation does not match (3)" {
    run bash -c "printf '%s\n' 1 '' '' '' '' '' '' '' rootpw rootpw '' /dev/sd | bash '$INSTALL' --dry-run 2>&1"
    [ "$status" -eq 3 ]
    [ ! -s "$STUB_LOG" ]
}
