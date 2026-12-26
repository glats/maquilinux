#!/usr/bin/env bats
# Tests for the compose-based live ISO builder in lib/iso.sh. Offline: every
# external tool (chroot, dnf5, dracut, mksquashfs, grub-mkrescue, mount,
# umount, mountpoint) is a stub on PATH that logs its arguments, and the
# build chroot is a fixture tree under $BATS_TEST_TMPDIR.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    W="$BATS_TEST_TMPDIR"
    STUB_LOG="$W/stub.log"
    : > "$STUB_LOG"
    export STUB_LOG

    PROJ="$W/proj"
    mkdir -p "$PROJ/images/profiles"
    ln -s "$ROOT/lib" "$PROJ/lib"
    ln -s "$ROOT/scripts" "$PROJ/scripts"
    ln -s "$ROOT/packages" "$PROJ/packages"
    ln -s "$ROOT/images/live" "$PROJ/images/live"
    ln -s "$ROOT/images/live-mate" "$PROJ/images/live-mate"
    ln -s "$ROOT/images/services" "$PROJ/images/services"
    git -C "$PROJ" init >/dev/null 2>&1
    git -C "$PROJ" -c user.email=t@example.com -c user.name=t -c commit.gpgsign=false \
        commit --allow-empty -qm init >/dev/null 2>&1

    printf '%s\n' '# the test profile' '' 'filesystem' '  linux  ' '@core' \
        'dracut # trailing comment' > "$PROJ/images/profiles/test.list"
    cp "$PROJ/images/profiles/test.list" "$PROJ/images/profiles/live-console.list"
    cp "$PROJ/images/profiles/test.list" "$PROJ/images/profiles/live-mate.list"

    DISK="$W/disk"
    mkdir -p "$DISK/base" "$DISK/layers/upper" "$DISK/layers/work" "$DISK/merged"
    IR="$DISK/merged/var/tmp/maqui-compose/live-console"
    mkdir -p "$IR/usr/lib/modules/6.6.0-maqui" "$IR/boot" "$IR/etc/init.d" "$IR/etc"
    : > "$IR/boot/vmlinuz-6.6.0-maqui"
    : > "$IR/etc/init.d/udev"
    : > "$IR/etc/init.d/dhcpcd"
    : > "$IR/etc/init.d/agetty"
    mkdir -p "$DISK/merged/etc/pki/rpm-gpg"
    : > "$DISK/merged/etc/pki/rpm-gpg/RPM-GPG-KEY-maquilinux"
    printf 'original motd\n' > "$IR/etc/motd"

    MATE_IR="$DISK/merged/var/tmp/maqui-compose/live-mate"
    mkdir -p "$MATE_IR/usr/lib/modules/6.6.0-maqui" "$MATE_IR/boot" "$MATE_IR/etc/init.d" "$MATE_IR/etc"
    : > "$MATE_IR/boot/vmlinuz-6.6.0-maqui"
    : > "$MATE_IR/etc/init.d/udev"
    : > "$MATE_IR/etc/init.d/dhcpcd"
    : > "$MATE_IR/etc/init.d/agetty"
    printf 'original motd\n' > "$MATE_IR/etc/motd"
    printf 'root:x:0:0:root:/root:/bin/bash\n' > "$MATE_IR/etc/passwd"
    printf 'root:*:20800::::::\n' > "$MATE_IR/etc/shadow"
    printf 'root:x:0:\nwheel:x:97:\n' > "$MATE_IR/etc/group"
    chmod 0600 "$MATE_IR/etc/shadow"

    BIN="$W/bin"
    mkdir -p "$BIN"
    local tool
    for tool in dnf5 mount umount; do
        cat > "$BIN/$tool" <<'EOF'
#!/usr/bin/env bash
echo "$(basename "$0") $*" >> "$STUB_LOG"
EOF
    done
    printf '#!/usr/bin/env bash\nexit 0\n' > "$BIN/mountpoint"
    cat > "$BIN/chroot" <<'EOF'
#!/usr/bin/env bash
echo "chroot $*" >> "$STUB_LOG"
if [ "${2:-}" = dracut ]; then
    [ "${STUB_FAIL:-}" = dracut ] && exit 1
    : > "$1/boot/initramfs-live.img"
    exit
fi
root="$1"
while [ "$#" -gt 0 ] && [ "$1" != -c ]; do shift; done
if [ "${STUB_EMPTY_INSTALLROOT:-}" = 1 ]; then
    for arg in "$@"; do
        case "$arg" in
            --installroot=*) installroot="${arg#--installroot=}" ;;
        esac
    done
    if [ -n "${installroot:-}" ]; then
        installroot="$root${installroot}"
        mkdir -p "$installroot/etc/init.d" "$installroot/etc"
        : > "$installroot/etc/init.d/udev"
        : > "$installroot/etc/init.d/dhcpcd"
    fi
fi
case "${2:-}" in
    'command -v mksquashfs && command -v grub-mkrescue && command -v xorriso && command -v mformat')
        [ "${STUB_FAIL:-}" != tools ]
        exit
        ;;
    'mksquashfs "$@"'|'grub-mkrescue "$@"')
        STUB_CHROOT_ROOT="$root" exec sh -c "$2" "${@:3}"
        ;;
esac
exit 0
EOF
    cat > "$BIN/mksquashfs" <<'EOF'
#!/usr/bin/env bash
echo "mksquashfs $*" >> "$STUB_LOG"
[ "${STUB_FAIL:-}" = mksquashfs ] && exit 1
printf 'squashfs\n' > "${STUB_CHROOT_ROOT:-}$2"
EOF
    cat > "$BIN/grub-mkrescue" <<'EOF'
#!/usr/bin/env bash
echo "grub-mkrescue $*" >> "$STUB_LOG"
out=""
staging=""
while [ $# -gt 0 ]; do
    case "$1" in
        -o) out="$2"; shift 2 ;;
        --) break ;;
        *) staging="$1"; shift ;;
    esac
done
staging="${STUB_CHROOT_ROOT:-}$staging"
out="${STUB_CHROOT_ROOT:-}$out"
if [ "${STUB_FAIL:-}" = mkrescue ]; then
    printf 'partial\n' > "$out"
    exit 1
fi
( cd "$staging" && find . -type f | LC_ALL=C sort ) > "$STUB_LOG.staging"
cp "$staging/boot/grub/grub.cfg" "$STUB_LOG.grub.cfg"
printf 'iso\n' > "$out"
EOF
    chmod +x "$BIN"/*
    export PATH="$BIN:$PATH"

    export MQL_PROJECT_ROOT="$PROJ"
    export MQL_ROOTFS="$DISK"
    export MQL_RELEASEVER=26.4
    export MQL_RELEASE_ALLOW_NONROOT=1
    unset MQL_COMPOSE_UNSIGNED

    source "$ROOT/lib/iso.sh"
}

ISO_OUT() { echo "$PROJ/out/maquilinux-26.4-live-console-x86_64.iso"; }
ROOTFS_OUT() { echo "${MQL_OUT_DIR:-$PROJ/out}/maquilinux-26.4-rootfs-x86_64.tar.xz"; }

@test "the profile list drops comments and blank lines" {
    run iso_profile_packages test
    [ "$status" -eq 0 ]
    [ "$output" = "$(printf 'filesystem\nlinux\n@core\ndracut')" ]
}

@test "the live-console profile lists the required packages one per line" {
    MQL_PROJECT_ROOT="$ROOT" run iso_profile_packages live-console
    [ "$status" -eq 0 ]
    expected="filesystem maquilinux maquilinux-release maquilinux-macros linux grub dracut openrc udev dhcpcd iproute2 ca-certificates curl dnf5 rpm bash coreutils util-linux e2fsprogs kbd kmod shadow procps-ng psmisc less vim man-db tzdata squashfs-tools maqui-installer maqui-zram dosfstools efibootmgr cryptsetup btrfs-progs sudo openssh chrony gzip"
    [ "$(printf '%s ' $output)" = "$expected " ]
    [ "$(wc -l < "$ROOT/images/profiles/live-console.list")" -eq 39 ]
}

@test "a missing profile exits 2" {
    run mql_release_compose nosuchprofile
    [ "$status" -eq 2 ]
    [ ! -s "$STUB_LOG" ]
}

@test "the real mql dispatches release compose and rejects a missing profile" {
    run env -u MQL_PROJECT_ROOT "$ROOT/mql" release compose nosuchprofile
    [ "$status" -eq 2 ]
}

@test "a profile line with several words is a usage error" {
    printf 'filesystem linux\n' > "$PROJ/images/profiles/bad.list"
    run mql_release_compose bad
    [ "$status" -eq 2 ]
}

@test "compose installs the profile into a fresh installroot with the candidate repo" {
    run mql_release_compose live-console
    [ "$status" -eq 0 ]
    line="$(grep '^chroot ' "$STUB_LOG" | grep dnf5)"
    [[ "$line" == *'rm -rf -- "$1"'*'/var/tmp/maqui-compose/live-console dnf5 install -y --installroot=/var/tmp/maqui-compose/live-console'* ]]
    [[ "$line" == *"--releasever=26.4"* ]]
    [[ "$line" == *"--repofrompath=candidate,/mnt/repo/x86_64"* ]]
    [[ "$line" == *"--repo=candidate "* ]]
    [[ "$line" == *"--repofrompath=candidate-noarch,/mnt/repo/noarch"* ]]
    [[ "$line" == *"--repo=candidate-noarch "* ]]
    [[ "$line" == *"--setopt=install_weak_deps=False"* ]]
    [[ "$line" == *"filesystem linux @core dracut"* ]]
    [[ "$line" == *"--setopt=candidate.gpgcheck=1"* ]]
    [[ "$line" == *"--setopt=candidate.gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-maquilinux"* ]]
    [[ "$line" == *"--setopt=candidate-noarch.gpgcheck=1"* ]]
    [[ "$line" == *"--setopt=candidate-noarch.gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-maquilinux"* ]]
    [[ "$line" == "chroot $DISK/merged "* ]]
}

@test "iso_compose_base installs packages and services without the live overlay" {
    run iso_compose_base live-console
    [ "$status" -eq 0 ]
    grep dnf5 "$STUB_LOG" | grep -q -- '--installroot=/var/tmp/maqui-compose/live-console'
    [ "$(readlink "$IR/etc/runlevels/sysinit/udev")" = "../../init.d/udev" ]
    [ ! -e "$IR/etc/maqui-live.files" ]
}

@test "iso_compose_base includes an existing multilib partner repository with matching gpg settings" {
    mkdir -p "$DISK/merged/mnt/repo/i686"
    run iso_compose_base live-console
    [ "$status" -eq 0 ]
    line="$(grep '^chroot ' "$STUB_LOG" | grep dnf5)"
    [[ "$line" == *"--repofrompath=candidate-i686,/mnt/repo/i686"* ]]
    [[ "$line" == *"--repo=candidate-i686 "* ]]
    [[ "$line" == *"--setopt=candidate-i686.gpgcheck=1"* ]]
    [[ "$line" == *"--setopt=candidate-i686.gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-maquilinux"* ]]
}

@test "MQL_COMPOSE_UNSIGNED=1 is rejected: signed RPMs required" {
    MQL_COMPOSE_UNSIGNED=1 run mql_release_compose live-console
    [ "$status" -eq 1 ]
    ! grep -q dnf5 "$STUB_LOG"
    [[ "$output" == *"MQL_COMPOSE_UNSIGNED=1 is not allowed: signed RPMs required"* ]]
}

@test "compose without a public key in the chroot exits 1" {
    rm "$DISK/merged/etc/pki/rpm-gpg/RPM-GPG-KEY-maquilinux"
    run mql_release_compose live-console
    [ "$status" -eq 1 ]
    ! grep -q dnf5 "$STUB_LOG"
}

@test "compose applies the image services to the installroot" {
    run mql_release_compose live-console
    [ "$status" -eq 0 ]
    [ "$(readlink "$IR/etc/runlevels/sysinit/udev")" = "../../init.d/udev" ]
    [ "$(readlink "$IR/etc/runlevels/default/dhcpcd")" = "../../init.d/dhcpcd" ]
}

@test "rootfs-console leaves both the root and its archive free of the live overlay" {
    rm -rf "$IR"
    STUB_EMPTY_INSTALLROOT=1 run mql_release_rootfs_console
    [ "$status" -eq 0 ]
    [ -f "$(ROOTFS_OUT)" ]
    [ -f "$(ROOTFS_OUT).sha256" ]
    [ -f "$(ROOTFS_OUT).evidence.json" ]
    [ ! -e "$IR/etc/maqui-live.files" ]
    ! tar -tJf "$(ROOTFS_OUT)" | grep -q 'etc/maqui-live.files'
    tar -tJf "$(ROOTFS_OUT)" | grep -q 'etc/init.d/udev'
    [ "$(jq -r '.artifacts[0].name' "$(ROOTFS_OUT).evidence.json")" = "$(basename "$(ROOTFS_OUT)")" ]
}

@test "rootfs-console refuses an existing output path" {
    mkdir -p "$(dirname "$(ROOTFS_OUT)")"
    printf 'prior\n' > "$(ROOTFS_OUT)"
    run mql_release_rootfs_console
    [ "$status" -eq 1 ]
    [ "$(cat "$(ROOTFS_OUT)")" = prior ]
    ! grep -q dnf5 "$STUB_LOG"
}

@test "the live overlay creates the autologin consoles and the autorun service" {
    run mql_release_compose live-console
    [ "$status" -eq 0 ]
    local tty
    for tty in tty1 ttyS0; do
        grep -qx 'agetty_options="--autologin root --noclear"' "$IR/etc/conf.d/agetty.$tty"
        [ "$(readlink "$IR/etc/init.d/agetty.$tty")" = agetty ]
        [ "$(readlink "$IR/etc/runlevels/default/agetty.$tty")" = "/etc/init.d/agetty.$tty" ]
    done
    [ "$(readlink "$IR/etc/runlevels/default/maqui-autorun")" = "/etc/init.d/maqui-autorun" ]
    [ ! -e "$IR/etc/init.d/maqui-autorun" ]
    grep -qx 'Maqui Linux live. Install: maqui-install' "$IR/etc/motd"
}

@test "the overlay records restore for existing paths and rm for new ones" {
    run mql_release_compose live-console
    [ "$status" -eq 0 ]
    files="$IR/etc/maqui-live.files"
    grep -qx 'restore /etc/motd' "$files"
    grep -qx 'rm /etc/conf.d/agetty.tty1' "$files"
    grep -qx 'rm /etc/conf.d/agetty.ttyS0' "$files"
    grep -qx 'rm /etc/init.d/agetty.tty1' "$files"
    grep -qx 'rm /etc/runlevels/default/maqui-autorun' "$files"
    ! grep -q '/etc/init.d/maqui-autorun' "$files"
    grep -qx 'rm /etc/maqui-live.files' "$files"
    ! grep -q 'rm /etc/motd' "$files"
    [ "$(cat "$IR/etc/motd.maqui-live-orig")" = "original motd" ]
}

@test "an existing symlink is preserved as the original, not followed" {
    ln -s /etc/init.d/agetty "$IR/etc/init.d/agetty.tty1"
    run mql_release_compose live-console
    [ "$status" -eq 0 ]
    [ "$(readlink "$IR/etc/init.d/agetty.tty1.maqui-live-orig")" = /etc/init.d/agetty ]
    [ "$(readlink "$IR/etc/init.d/agetty.tty1")" = agetty ]
    grep -qx 'restore /etc/init.d/agetty.tty1' "$IR/etc/maqui-live.files"
}

@test "the live-mate overlay places its files and records their undo entries" {
    run mql_release_compose live-mate
    [ "$status" -eq 0 ]
    files="$MATE_IR/etc/maqui-live.files"

    grep -qx 'autologin-user=live' "$MATE_IR/etc/lightdm/lightdm.conf"
    grep -qx 'autologin-session=mate' "$MATE_IR/etc/lightdm/lightdm.conf"
    grep -qx 'allow-guest=false' "$MATE_IR/etc/lightdm/lightdm.conf"
    [ "$(stat -c %a "$MATE_IR/etc/lightdm/lightdm.conf")" = 644 ]

    [ -f "$MATE_IR/usr/share/applications/install-maqui.desktop" ]
    grep -qx 'Exec=pkexec /usr/bin/calamares' "$MATE_IR/usr/share/applications/install-maqui.desktop"

    rule="$MATE_IR/etc/polkit-1/rules.d/49-maqui-install.rules"
    [ "$(stat -c %a "$rule")" = 644 ]
    if [ "$EUID" -eq 0 ]; then
        [ "$(stat -c %U:%G "$rule")" = root:root ]
        [ "$(stat -c %U:%G "$MATE_IR/etc/lightdm/lightdm.conf")" = root:root ]
        [ "$(stat -c %U:%G "$MATE_IR/usr/share/applications/install-maqui.desktop")" = root:root ]
    fi
    grep -q 'io.calamares.calamares.pkexec.run' "$rule"
    grep -q '/usr/bin/calamares' "$rule"
    grep -q 'subject.user == "live"' "$rule"
    ! grep -q 'org.freedesktop.policykit.exec"' "$rule"

    [ "$(readlink "$MATE_IR/etc/runlevels/default/lightdm")" = /etc/init.d/lightdm ]
    [ "$(readlink "$MATE_IR/etc/runlevels/default/dbus")" = /etc/init.d/dbus ]
    [ "$(readlink "$MATE_IR/etc/runlevels/default/elogind")" = /etc/init.d/elogind ]
    [ "$(readlink "$MATE_IR/etc/runlevels/default/NetworkManager")" = /etc/init.d/NetworkManager ]
    [ "$(readlink "$MATE_IR/etc/runlevels/default/maqui-autorun")" = /etc/init.d/maqui-autorun ]
    [ ! -e "$MATE_IR/etc/runlevels/default/dhcpcd" ]

    grep -qx 'rm /etc/lightdm/lightdm.conf' "$files"
    grep -qx 'rm /usr/share/applications/install-maqui.desktop' "$files"
    grep -qx 'rm /etc/polkit-1/rules.d/49-maqui-install.rules' "$files"
    grep -qx 'rm /etc/runlevels/default/lightdm' "$files"
    grep -qx 'rm /etc/runlevels/default/dbus' "$files"
    grep -qx 'rm /etc/runlevels/default/elogind' "$files"
    grep -qx 'rm /etc/runlevels/default/NetworkManager' "$files"
    grep -qx 'restore /etc/motd' "$files"
    grep -qx 'restore /etc/passwd' "$files"
    grep -qx 'restore /etc/group' "$files"
    grep -qx 'restore /etc/shadow' "$files"
    grep -qx 'rm /home/live' "$files"
    ! grep -q 'Desktop/install-maqui' "$files"
    grep -qx 'rm /etc/maqui-live.files' "$files"
    ! grep -q 'rm /etc/motd' "$files"

    grep -qx 'live:x:1000:1000:Maqui Linux Live:/home/live:/bin/bash' "$MATE_IR/etc/passwd"
    grep -qx 'live:x:1000:' "$MATE_IR/etc/group"
    grep -qx 'live::20800:0:99999:7:::' "$MATE_IR/etc/shadow"
    ! grep -q '^wheel:.*live' "$MATE_IR/etc/group"
    [ "$(stat -c %a "$MATE_IR/etc/passwd")" = 644 ]
    [ "$(stat -c %a "$MATE_IR/etc/group")" = 644 ]
    [ "$(stat -c %a "$MATE_IR/etc/shadow")" = 600 ]
    [ -d "$MATE_IR/home/live" ]
    [ "$(stat -c %a "$MATE_IR/home/live")" = 700 ]
    if [ "$EUID" -eq 0 ]; then
        [ "$(stat -c %U "$MATE_IR/home/live")" = live ]
    fi

    local icon="$MATE_IR/home/live/Desktop/install-maqui.desktop"
    [ -f "$icon" ]
    [ "$(stat -c %a "$icon")" = 755 ]
    grep -qx 'Exec=pkexec /usr/bin/calamares' "$icon"
    if [ "$EUID" -eq 0 ]; then
        [ "$(stat -c %U:%G "$icon")" = live:live ]
    fi
    [ "$(cat "$MATE_IR/etc/passwd.maqui-live-orig")" = "root:x:0:0:root:/root:/bin/bash" ]

    grep -qx 'Maqui Linux live (MATE)' "$MATE_IR/etc/motd"
    ! grep -qi 'autologin root' "$MATE_IR/etc/motd"
    [ "$(cat "$MATE_IR/etc/motd.maqui-live-orig")" = "original motd" ]
}

@test "the live-mate overlay ships an executable Install Maqui launcher on the live desktop" {
    local src="$ROOT/images/live-mate/rootfs/home/live/Desktop/install-maqui.desktop"
    [ -f "$src" ] || { echo "missing $src"; return 1; }
    [ "$(stat -c %a "$src")" = 755 ] || {
        echo "launcher is not executable: $(stat -c %a "$src")"
        return 1
    }
    grep -qx '\[Desktop Entry\]' "$src"
    grep -qx 'Exec=pkexec /usr/bin/calamares' "$src"
    grep -qx 'Type=Application' "$src"
    grep -qE '^Name=Install Maqui$' "$src"

    local sys="$ROOT/images/live-mate/rootfs/usr/share/applications/install-maqui.desktop"
    [ -f "$sys" ] || { echo "missing menu entry $sys"; return 1; }
    diff -q "$src" "$sys" >/dev/null || {
        echo "the desktop launcher and the menu entry must stay identical"
        return 1
    }
}

@test "the live-mate undo records restore every original when replayed" {
    run mql_release_compose live-mate
    [ "$status" -eq 0 ]
    local files="$MATE_IR/etc/maqui-live.files" record path
    while IFS= read -r record; do
        case "$record" in
            'restore '*)
                path="${record#restore }"
                [ -e "$MATE_IR$path.maqui-live-orig" ] || {
                    echo "no saved original for $path"
                    return 1
                }
                ;;
            'rm '*)
                path="${record#rm }"
                [ -e "$MATE_IR$path" ] || [ -L "$MATE_IR$path" ] || {
                    echo "$path listed for removal does not exist"
                    return 1
                }
                ;;
            *) echo "unexpected record: $record"; return 1 ;;
        esac
    done < "$files"

    rm -f "$MATE_IR/etc/lightdm/lightdm.conf" \
        "$MATE_IR/usr/share/applications/install-maqui.desktop" \
        "$MATE_IR/etc/polkit-1/rules.d/49-maqui-install.rules" \
        "$MATE_IR/etc/runlevels/default/lightdm"
    mv -f "$MATE_IR/etc/motd.maqui-live-orig" "$MATE_IR/etc/motd"
    [ "$(cat "$MATE_IR/etc/motd")" = "original motd" ]
    [ ! -e "$MATE_IR/etc/lightdm/lightdm.conf" ]
    [ ! -e "$MATE_IR/usr/share/applications/install-maqui.desktop" ]
    [ ! -e "$MATE_IR/etc/polkit-1/rules.d/49-maqui-install.rules" ]
    [ ! -e "$MATE_IR/etc/runlevels/default/lightdm" ]
}

@test "a path in both overlays keeps the true original exactly once" {
    mkdir -p "$MATE_IR/etc/lightdm"
    printf 'distro lightdm.conf\n' > "$MATE_IR/etc/lightdm/lightdm.conf"
    run mql_release_compose live-mate
    [ "$status" -eq 0 ]
    local files="$MATE_IR/etc/maqui-live.files"

    grep -qx 'autologin-user=live' "$MATE_IR/etc/lightdm/lightdm.conf"
    [ "$(cat "$MATE_IR/etc/lightdm/lightdm.conf.maqui-live-orig")" = "distro lightdm.conf" ]
    [ "$(grep -c 'restore /etc/lightdm/lightdm.conf' "$files")" -eq 1 ]
    [ "$(grep -c 'lightdm/lightdm.conf' "$files")" -eq 1 ]
    [ "$(find "$MATE_IR/etc/lightdm" -name '*.maqui-live-orig' | wc -l)" -eq 1 ]

    grep -qx 'restore /etc/motd' "$files"
    [ "$(grep -c 'etc/motd' "$files")" -eq 1 ]
    [ "$(cat "$MATE_IR/etc/motd.maqui-live-orig")" = "original motd" ]
}

@test "live-console ignores the live-mate overlay" {
    run mql_release_compose live-console
    [ "$status" -eq 0 ]
    [ ! -e "$IR/etc/lightdm/lightdm.conf" ]
    [ ! -e "$IR/usr/share/applications/install-maqui.desktop" ]
    [ ! -e "$IR/etc/polkit-1/rules.d/49-maqui-install.rules" ]
    [ ! -e "$IR/etc/runlevels/default/lightdm" ]
    ! grep -q lightdm "$IR/etc/maqui-live.files"
    grep -qx 'Maqui Linux live. Install: maqui-install' "$IR/etc/motd"
    [ "$(cat "$IR/etc/maqui-live.files")" = "$(printf '%s\n' \
        'rm /etc/conf.d/agetty.tty1' \
        'rm /etc/conf.d/agetty.ttyS0' \
        'rm /etc/init.d/agetty.tty1' \
        'rm /etc/init.d/agetty.ttyS0' \
        'restore /etc/motd' \
        'rm /etc/runlevels/default/agetty.tty1' \
        'rm /etc/runlevels/default/agetty.ttyS0' \
        'rm /etc/runlevels/default/maqui-autorun' \
        'rm /etc/maqui-live.files')" ]
}

@test "grub.cfg carries the volume ID in all three entries" {
    run iso_grub_cfg MAQUILINUX_2604 26.4
    [ "$status" -eq 0 ]
    [ "$(grep -c 'root=live:CDLABEL=MAQUILINUX_2604 rd.live.image' <<< "$output")" -eq 3 ]
    [ "$(grep -c '^menuentry' <<< "$output")" -eq 3 ]
    [ "$(grep -c 'initrd /boot/initramfs.img' <<< "$output")" -eq 3 ]
    grep -qx 'serial --unit=0 --speed=115200' <<< "$output"
    grep -qx 'terminal_input console serial' <<< "$output"
    grep -qx 'terminal_output console serial' <<< "$output"
    grep -qx 'set timeout=5' <<< "$output"
    grep -q 'menuentry "Maqui Linux 26.4 Live"' <<< "$output"
    grep -q 'menuentry "Maqui Linux 26.4 Live (safe graphics)"' <<< "$output"
    grep -q 'menuentry "Maqui Linux 26.4 Live (debug)"' <<< "$output"
    [ "$(grep -c 'console=tty0 console=ttyS0,115200' <<< "$output")" -eq 3 ]
    [ "$(grep -c nomodeset <<< "$output")" -eq 1 ]
    [ "$(grep -c 'rd.debug rd.shell' <<< "$output")" -eq 1 ]
}

@test "the volume ID derives from the release version" {
    run iso_volume_id 26.4
    [ "$output" = MAQUILINUX_2604 ]
    run iso_volume_id 26.10
    [ "$output" = MAQUILINUX_2610 ]
    run iso_volume_id garbage
    [ "$status" -ne 0 ]
}

@test "the ISO build runs dracut in the installroot with the bind mounts and unmounts them" {
    run mql_release_iso live-console
    [ "$status" -eq 0 ]
    grep -qx "chroot $IR dracut --force --no-hostonly --add dmsquash-live --kver 6.6.0-maqui /boot/initramfs-live.img" "$STUB_LOG"
    local fs
    for fs in dev proc sys; do
        grep -qx "mount --bind /$fs $IR/$fs" "$STUB_LOG"
        grep -q "^umount .*$IR/$fs\$" "$STUB_LOG"
    done
    [ "$(grep -n '^mount ' "$STUB_LOG" | head -1 | cut -d: -f1)" -lt "$(grep -n ' dracut --force' "$STUB_LOG" | head -1 | cut -d: -f1)" ]
    [ "$(grep -n '^umount ' "$STUB_LOG" | tail -1 | cut -d: -f1)" -lt "$(grep -n '^mksquashfs' "$STUB_LOG" | cut -d: -f1)" ]
}

@test "the bind mounts are unmounted when dracut fails" {
    STUB_FAIL=dracut run mql_release_iso live-console
    [ "$status" -ne 0 ]
    grep -q "^umount .*$IR/sys\$" "$STUB_LOG"
    ! grep -q '^mksquashfs' "$STUB_LOG"
    [ ! -e "$(ISO_OUT)" ]
}

@test "the ISO is staged, squashed and mastered inside the build chroot" {
    run mql_release_iso live-console
    [ "$status" -eq 0 ]
    grep -E ' mksquashfs "\$@" .* /var/tmp/maqui-compose/live-console /var/tmp/maqui-iso/build\.[^ /]+/tree/LiveOS/squashfs.img -comp zstd -Xcompression-level 15 -noappend$' "$STUB_LOG" |
        grep -Fq "chroot $DISK/merged "
    grep -E ' grub-mkrescue "\$@" sh --fonts= -o /var/tmp/maqui-iso/build\.[^ /]+/image.iso /var/tmp/maqui-iso/build\.[^ /]+/tree -- -volid MAQUILINUX_2604$' "$STUB_LOG" |
        grep -Fq "chroot $DISK/merged "
    [ "$(cat "$STUB_LOG.staging")" = "$(printf './LiveOS/squashfs.img\n./boot/grub/grub.cfg\n./boot/initramfs.img\n./boot/vmlinuz')" ]
    [ "$(grep -c 'CDLABEL=MAQUILINUX_2604' "$STUB_LOG.grub.cfg")" -eq 3 ]
    [ -f "$(ISO_OUT)" ]
    [ -z "$(find "$DISK/merged/var/tmp/maqui-iso" -mindepth 1 -print)" ]
    (cd "$PROJ/out" && sha256sum -c "$(basename "$(ISO_OUT)").sha256")
}

@test "missing build chroot ISO tools stop the job before compose" {
    STUB_FAIL=tools run mql_release_iso live-console
    [ "$status" -eq 1 ]
    [[ "$output" == *'Missing ISO tools in the build chroot: install squashfs-tools grub libisoburn mtools'* ]]
    grep -F "chroot $DISK/merged " "$STUB_LOG" | grep -Fq 'command -v mksquashfs'
    ! grep -q dnf5 "$STUB_LOG"
    [ ! -e "$(ISO_OUT)" ]
}

@test "mastering errors keep the existing ISO and remove only the owned staging" {
    local staging="$DISK/merged/var/tmp/maqui-iso" failure
    mkdir -p "$PROJ/out" "$staging/build.unrelated"
    printf 'prior ISO\n' > "$(ISO_OUT)"
    printf 'keep\n' > "$staging/build.unrelated/sentinel"
    for failure in mksquashfs mkrescue; do
        STUB_FAIL="$failure" run mql_release_iso live-console
        [ "$status" -eq 1 ]
        [ "$(< "$(ISO_OUT)")" = 'prior ISO' ]
        [ "$(find "$staging" -mindepth 1 -maxdepth 1 -printf '%f\n')" = build.unrelated ]
        [ "$(< "$staging/build.unrelated/sentinel")" = keep ]
    done
}

@test "a symlinked ISO staging directory is not followed" {
    local outside="$W/outside"
    mkdir "$outside"
    ln -s "$outside" "$DISK/merged/var/tmp/maqui-iso"
    run mql_release_iso live-console
    [ "$status" -eq 1 ]
    [ -z "$(find "$outside" -mindepth 1 -print)" ]
    [ ! -e "$(ISO_OUT)" ]
}

@test "dot-only profile aliases cannot target the compose directory or its parent" {
    cp "$PROJ/images/profiles/test.list" "$PROJ/images/profiles/..list"
    cp "$PROJ/images/profiles/test.list" "$PROJ/images/profiles/...list"
    run mql_release_compose .
    [ "$status" -eq 2 ]
    run mql_release_iso ..
    [ "$status" -eq 2 ]
    [ ! -s "$STUB_LOG" ]
}

@test "a signed compose records packages-signed 0 in the manifest" {
    run mql_release_iso live-console
    [ "$status" -eq 0 ]
    m="$(ISO_OUT).evidence.json"
    [ "$(jq -r .kind "$m")" = build ]
    [ "$(jq -r .stage "$m")" = R1 ]
    [ "$(jq -r .role "$m")" = builder ]
    [ "$(jq -r .arch "$m")" = x86_64 ]
    [ "$(jq -r '[.checks[].id] | join(",")' "$m")" = "compose,dracut,squashfs,mkrescue,packages-signed" ]
    [ "$(jq -r '.checks[] | select(.id=="packages-signed") | .exit' "$m")" = 0 ]
    [ "$(jq -r .result "$m")" = pass ]
    [ "$(jq -r '.artifacts[0].name' "$m")" = "$(basename "$(ISO_OUT)")" ]
    run "$ROOT/scripts/evidence-manifest.sh" verify "$m" "$(ISO_OUT)"
    [ "$status" -eq 0 ]
}

@test "MQL_COMPOSE_UNSIGNED=1 is rejected in ISO build: signed RPMs required" {
    MQL_COMPOSE_UNSIGNED=1 run mql_release_iso live-console
    [ "$status" -eq 1 ]
    ! grep -q dnf5 "$STUB_LOG"
    [[ "$output" == *"MQL_COMPOSE_UNSIGNED=1 is not allowed: signed RPMs required"* ]]
}

@test "a missing profile stops the ISO build with exit 2" {
    run mql_release_iso nosuchprofile
    [ "$status" -eq 2 ]
}

@test "no kernel module directory is an error" {
    rmdir "$IR/usr/lib/modules/6.6.0-maqui"
    run mql_release_iso live-console
    [ "$status" -eq 1 ]
    ! grep -q ' dracut --force' "$STUB_LOG"
}

@test "several kernel module directories are an error" {
    mkdir "$IR/usr/lib/modules/6.7.0-maqui"
    run mql_release_iso live-console
    [ "$status" -eq 1 ]
    ! grep -q ' dracut --force' "$STUB_LOG"
}

@test "the ISO build refuses a non-root caller without the test switch" {
    unset MQL_RELEASE_ALLOW_NONROOT
    [ "$EUID" -ne 0 ] || skip "running as root"
    run mql_release_iso live-console
    [ "$status" -eq 1 ]
    [ ! -s "$STUB_LOG" ]
}

@test "the maqui-autorun init script is a valid shell script with the probe contract" {
    f="$ROOT/packages/maqui-installer/sources/maqui-autorun.initd"
    sh -n "$f"
    head -1 "$f" | grep -q 'openrc-run'
    grep -q 'need localmount' "$f"
    grep -q 'after net' "$f"
    grep -q 'MAQUI_PROBE' "$f"
    grep -q '/run/maqui-probe' "$f"
    grep -q 'maqui.autoinstall' "$f"
    grep -q 'MAQUI_ANSWERS' "$f"
    grep -q 'maqui-install --config /run/maqui-answers/install.conf' "$f"
    grep -q 'MAQUI_PROBE_1_EXIT:' "$f"
}

@test "CI reaches the ISO build without host mastering tools" {
    source "$ROOT/lib/ci.sh"
    command() {
        case "$*" in
            '-v xorriso'|'-v mksquashfs'|'-v grub-mkrescue') return 1 ;;
        esac
        builtin command "$@"
    }
    ci_setup_iso_chroot() { :; }
    ci_check_rpms() { :; }
    ci_release_rootfs() { :; }
    ci_build_iso() { printf '%s\n' 'building the live ISO'; }
    ci_write_checksums() { :; }
    run ci_iso --version fixture
    [ "$status" -eq 0 ]
    [[ "$output" == *'building the live ISO'* ]]
}

@test "CI propagates mastering failure instead of moving a previous ISO" {
    source "$ROOT/lib/ci.sh"
    mkdir -p "$PROJ/out"
    truncate -s 100M "$(ISO_OUT)"
    cat > "$PROJ/mql" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*"
exit 47
EOF
    chmod +x "$PROJ/mql"
    sudo() { shift; "$@"; }
    run ci_build_iso fixture
    [ "$status" -eq 47 ]
    [ "$output" = 'release iso live-console' ]
    [ -f "$(ISO_OUT)" ]
    [ ! -e "$PROJ/maquilinux-fixture.iso" ]
}
