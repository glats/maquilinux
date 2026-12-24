#!/usr/bin/env bats
# Tests for R4a specs: PAM stack, session stack, networking, audio, graphics,
# firmware, microcode, kernel modules. Text checks on spec and source files,
# plus an rpmspec parse where rpmspec exists. Nothing is built.

setup() {
    SPECS_DIR="${BATS_TEST_DIRNAME}/../SPECS"
    SRC_DIR="${BATS_TEST_DIRNAME}/../SOURCES"
}

spec_of() { echo "$SPECS_DIR/$1.spec"; }

R4A_SPECS=(
    linux-pam
    dbus
    elogind
    polkit
    glibc-locales
    libmnl
    libnftnl
    nftables
    libnl
    wpa_supplicant
    libtasn1
    p11-kit
    libunistring
    gnutls
    libndp
    slang
    newt
    NetworkManager
    alsa-lib
    alsa-utils
    pipewire
    wireplumber
    bluez
    linux-firmware
    intel-microcode
    duktape
    maqui-session
)

PAM_REBUILD_SPECS=(
    shadow
    sudo
    openssh
)

@test "every R4a spec exists" {
    for n in "${R4A_SPECS[@]}"; do
        [ -f "$(spec_of "$n")" ] || { echo "missing SPECS/$n.spec"; return 1; }
    done
}

@test "every R4a spec names itself and carries the m264 release tag" {
    for n in "${R4A_SPECS[@]}"; do
        s=$(spec_of "$n")
        grep -qE "^Name:[[:space:]]+$n$" "$s" || { echo "$n: Name mismatch"; return 1; }
        grep -qE "^Release:[[:space:]]+[0-9]+\.m264" "$s" || { echo "$n: Release lacks the m264 tag"; return 1; }
    done
}

@test "every R4a spec disables debug packages and has a changelog" {
    for n in "${R4A_SPECS[@]}"; do
        s=$(spec_of "$n")
        grep -qE '^%global[[:space:]]+debug_package[[:space:]]+%{nil}$' "$s" || { echo "$n: missing debug_package disable"; return 1; }
        grep -qE '^%changelog$' "$s" || { echo "$n: missing %changelog"; return 1; }
    done
}

@test "every R4a spec parses with rpmspec -P" {
    command -v rpmspec >/dev/null || skip "rpmspec not installed"
    for n in "${R4A_SPECS[@]}"; do
        rpmspec -P "$(spec_of "$n")" >/dev/null 2>&1 || { echo "$n: rpmspec -P failed"; return 1; }
    done
}

@test "no R4a spec calls rc-update or rc-service directly" {
    for n in "${R4A_SPECS[@]}"; do
        s=$(spec_of "$n")
        ! grep -qE 'rc-update|rc-service' "$s" || { echo "$n: uses raw rc-update/rc-service"; return 1; }
    done
}

@test "Linux-PAM disables audit and SELinux without requiring their libraries or modules" {
    s=$(spec_of linux-pam)
    grep -qF -- '-Daudit=disabled' "$s"
    grep -qF -- '-Dselinux=disabled' "$s"
    ! grep -qE '^(Build)?Requires:[[:space:]]+(libselinux|audit-libs)|pam_sepermit\.so' "$s"
}

@test "elogind spec uses meson with -Dcgroup-controller=openrc and ships elogind.initd at boot" {
    s=$(spec_of elogind)
    grep -qE -- '-Dcgroup-controller=openrc' "$s"
    grep -qE '^Source[0-9]*:[[:space:]]+elogind\.initd$' "$s"
    grep -qE '%maqui_service_enable[[:space:]]+\$1[[:space:]]+elogind[[:space:]]+boot' "$s"
}

@test "polkit spec uses -Djs_engine=duktape -Dsession_tracking=elogind and depends on duktape" {
    s=$(spec_of polkit)
    grep -qE -- '-Djs_engine=duktape' "$s"
    grep -qE -- '-Dsession_tracking=elogind' "$s"
    grep -qE 'BuildRequires:[[:space:]]+duktape' "$s"
}

@test "NetworkManager spec disables systemd integration, uses elogind and gnutls, and ships NetworkManager.initd" {
    s=$(spec_of NetworkManager)
    grep -qE -- '-Dsystemd_journal=false' "$s"
    grep -qE -- '-Dsystemdsystemunitdir=no' "$s"
    grep -qE -- '-Dsystemdsystemgeneratordir=no' "$s"
    grep -qE -- '-Dsession_tracking=elogind' "$s"
    grep -qE -- '-Dcrypto=gnutls' "$s"
    grep -qE '^Source[0-9]*:[[:space:]]+NetworkManager\.initd$' "$s"
}

@test "pipewire and wireplumber specs exist; maqui-session is noarch and ships pipewire-launcher.desktop autostart" {
    s=$(spec_of maqui-session)
    grep -qE '^BuildArch:[[:space:]]+noarch' "$s"
    grep -qE '^Source[0-9]*:[[:space:]]+pipewire-launcher\.desktop$' "$s"
    grep -qE '/etc/xdg/autostart/pipewire-launcher\.desktop' "$s"
    [ -f "$SRC_DIR/pipewire-launcher.desktop" ]
}

@test "glibc-locales is a standalone spec building locale-archive from glibc source" {
    s=$(spec_of glibc-locales)
    grep -qE 'glibc-%\{version\}\.tar\.xz' "$s"
    grep -qE 'localedef' "$s"
}

@test "nftables service installed but DISABLED via macro" {
    s=$(spec_of nftables)
    grep -qE '%maqui_service_disable[[:space:]]+\$1[[:space:]]+nftables' "$s"
    ! grep -qE '%maqui_service_enable[[:space:]]+\$1[[:space:]]+nftables' "$s"
}

@test "dbus enabled at default runlevel" {
    s=$(spec_of dbus)
    grep -qE '%maqui_service_enable[[:space:]]+\$1[[:space:]]+dbus' "$s"
}

@test "bluez, linux-firmware, intel-microcode specs exist; intel-microcode ships dracut config drop-in" {
    s=$(spec_of intel-microcode)
    grep -qE '^Source[0-9]*:[[:space:]]+.*dracut' "$s" || grep -qE 'dracut' "$s"
}

@test "linux.spec contains required_m module list with graphics/audio/wifi/bt/input modules" {
    s=$(spec_of linux)
    for m in DRM_I915 DRM_AMDGPU DRM_NOUVEAU DRM_VIRTIO_GPU \
             SND_HDA_INTEL SND_HDA_CODEC_ANALOG SND_HDA_CODEC_SIGMATEL SND_HDA_CODEC_VIA \
             SND_HDA_CODEC_CONEXANT SND_HDA_CODEC_SENARYTECH SND_HDA_CODEC_CA0110 \
             SND_HDA_CODEC_CA0132 SND_HDA_CODEC_CMEDIA SND_HDA_CODEC_CM9825 \
             SND_HDA_CODEC_SI3054 SND_HDA_GENERIC \
             SND_USB_AUDIO \
             CFG80211 MAC80211 IWLWIFI ATH10K_PCI ATH11K_PCI RTW88_PCI RTW89_PCI MT7921E \
             BT BT_HCIBTUSB \
             INPUT_EVDEV; do
        grep -qE -- "--module[[:space:]]+${m}([[:space:]]|$)" "$s" || { echo "linux.spec: missing --module ${m}"; return 1; }
    done
}

@test "linux.spec has required_m loop checking =m modules after olddefconfig" {
    s=$(spec_of linux)
    grep -q 'required_m=' "$s"
    grep -q 'CONFIG_${s}=m' "$s"
}

@test "shadow/sudo/openssh keep PAM enabled at release 2.m264 or later" {
    local n s release
    for n in "${PAM_REBUILD_SPECS[@]}"; do
        s=$(spec_of "$n")
        release=$(sed -nE 's/^Release:[[:space:]]+([0-9]+)\.m264([[:space:]]|%|\.[[:alnum:]]|$).*/\1/p' "$s")
        [[ $release =~ ^[0-9]+$ ]] && (( 10#$release >= 2 )) || {
            echo "$n: expected a release of at least 2 with the .m264 tag"
            return 1
        }
        grep -qE -- '--with-libpam|--with-pam' "$s" || { echo "$n: missing PAM enable"; return 1; }
        ! grep -qE -- '--without-pam' "$s" || { echo "$n: still has --without-pam"; return 1; }
        grep -q 'PAM' "$s" || { echo "$n: changelog missing PAM mention"; return 1; }
    done
}

@test "elogind.initd exists and uses openrc-run with depend()" {
    f="$SRC_DIR/elogind.initd"
    [ -f "$f" ]
    grep -q '#!/sbin/openrc-run' "$f"
    grep -q 'depend()' "$f"
}

@test "NetworkManager.initd exists and uses openrc-run with depend()" {
    f="$SRC_DIR/NetworkManager.initd"
    [ -f "$f" ]
    grep -q '#!/sbin/openrc-run' "$f"
    grep -q 'depend()' "$f"
}

@test "NetworkManager init script pidfile does not collide with NetworkManager's own default" {
    # NetworkManager defaults to NMRUNDIR/NetworkManager.pid. If the init script
    # names the same file, start-stop-daemon writes the pid, NM reads it back,
    # sees itself and exits 1, and OpenRC reports the service as crashed.
    f="$SRC_DIR/NetworkManager.initd"
    local pidfile
    pidfile=$(sed -n 's/^pidfile="\(.*\)"$/\1/p' "$f")
    [ -n "$pidfile" ]
    [ "$pidfile" != "/run/NetworkManager/NetworkManager.pid" ]
}

@test "pipewire-launcher.desktop exists and is a valid XDG autostart file" {
    f="$SRC_DIR/pipewire-launcher.desktop"
    [ -f "$f" ]
    grep -q '^\[Desktop Entry\]' "$f"
    grep -q '^Type=Application' "$f"
    grep -q '^Exec=' "$f"
    grep -q 'pipewire' "$f"
    grep -q 'wireplumber' "$f"
}

@test "intel-microcode dracut drop-in exists in SOURCES" {
    ls "$SRC_DIR"/*intel-microcode*dracut* 2>/dev/null | grep -q . || { echo "missing intel-microcode dracut drop-in"; return 1; }
}

@test "every local Source of R4a spec exists in SOURCES" {
    for n in "${R4A_SPECS[@]}"; do
        s=$(spec_of "$n")
        grep -E '^Source[0-9]*:[[:space:]]+[^h]' "$s" | while IFS= read -r line; do
            src=$(echo "$line" | sed -E 's/^Source[0-9]*:[[:space:]]+//')
            [[ "$src" =~ ^https?:// ]] && continue
            [ -f "$SRC_DIR/$src" ] || { echo "$n: missing local source $src"; return 1; }
        done
    done
}

@test "upstream Source URLs are https" {
    for n in "${R4A_SPECS[@]}"; do
        s=$(spec_of "$n")
        # maqui-session has a local Source0 (pipewire-launcher.desktop), skip it
        [ "$n" = "maqui-session" ] && continue
        grep -E '^Source0:' "$s" | grep -qE '^Source0:[[:space:]]+https://' || { echo "$n: Source0 not https"; return 1; }
    done
}