#!/usr/bin/env bats
# R4c Flatpak, Snapshots, fwupd, Secure Boot, Desktop groups spec tests

setup() {
    ROOT="/home/glats/Project/maquilinux"
    SPECS="$ROOT/SPECS"
    SOURCES="$ROOT/SOURCES"
    IMAGES="$ROOT/images"
}

# ============================================================================
# 1. Flatpak specs
# ============================================================================

FLATPAK_SPECS=(
    "bubblewrap.spec"
    "xdg-dbus-proxy.spec"
    "fuse3.spec"
    "ostree.spec"
    "appstream.spec"
    "json-glib.spec"
    "flatpak.spec"
    "xdg-desktop-portal-gtk.spec"
    "maqui-flathub.spec"
)

@test "every Flatpak spec exists" {
    for spec in "${FLATPAK_SPECS[@]}"; do
        [ -f "$SPECS/$spec" ] || { echo "Missing $spec"; exit 1; }
    done
}

@test "every Flatpak spec parses with rpmspec -P" {
    for spec in "${FLATPAK_SPECS[@]}"; do
        rpmspec -P "$SPECS/$spec" >/dev/null 2>&1 || { echo "Failed to parse $spec"; exit 1; }
    done
}

@test "every Flatpak spec has Release 1.m264" {
    for spec in "${FLATPAK_SPECS[@]}"; do
        rel=$(rpmspec -q --qf '%{RELEASE}\n' "$SPECS/$spec" | head -1)
        [[ "$rel" == "1.m264" ]] || { echo "$spec Release is $rel, expected 1.m264"; exit 1; }
    done
}

@test "no raw rc-update in any Flatpak spec" {
    for spec in "${FLATPAK_SPECS[@]}"; do
        ! grep -q 'rc-update' "$SPECS/$spec" || { echo "rc-update found in $spec"; exit 1; }
    done
}

@test "maqui-flathub spec is noarch" {
    arch=$(rpmspec -q --qf '%{ARCH}\n' "$SPECS/maqui-flathub.spec" | head -1)
    [[ "$arch" == "noarch" ]] || { echo "maqui-flathub arch is $arch, expected noarch"; exit 1; }
}

@test "maqui-flathub %post has flatpak remote-add with || :" {
    grep -q 'flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo || :' "$SPECS/maqui-flathub.spec" || { echo "maqui-flathub %post missing required remote-add line"; exit 1; }
}

# ============================================================================
# 2. Snapshot specs
# ============================================================================

SNAPSHOT_SPECS=(
    "boost.spec"
    "snapper.spec"
    "grub-btrfs.spec"
    "maqui-snapshots.spec"
)

@test "every Snapshot spec exists" {
    for spec in "${SNAPSHOT_SPECS[@]}"; do
        [ -f "$SPECS/$spec" ] || { echo "Missing $spec"; exit 1; }
    done
}

@test "every Snapshot spec parses with rpmspec -P" {
    for spec in "${SNAPSHOT_SPECS[@]}"; do
        rpmspec -P "$SPECS/$spec" >/dev/null 2>&1 || { echo "Failed to parse $spec"; exit 1; }
    done
}

@test "every Snapshot spec has Release 1.m264" {
    for spec in "${SNAPSHOT_SPECS[@]}"; do
        rel=$(rpmspec -q --qf '%{RELEASE}\n' "$SPECS/$spec" | head -1)
        [[ "$rel" == "1.m264" ]] || { echo "$spec Release is $rel, expected 1.m264"; exit 1; }
    done
}

@test "no raw rc-update in any Snapshot spec" {
    for spec in "${SNAPSHOT_SPECS[@]}"; do
        ! grep -q 'rc-update' "$SPECS/$spec" || { echo "rc-update found in $spec"; exit 1; }
    done
}

@test "maqui-snapshots spec is noarch" {
    arch=$(rpmspec -q --qf '%{ARCH}\n' "$SPECS/maqui-snapshots.spec" | head -1)
    [[ "$arch" == "noarch" ]] || { echo "maqui-snapshots arch is $arch, expected noarch"; exit 1; }
}

@test "maqui-snapshots ships /etc/dnf/libdnf5-plugins/actions.d/snapper.actions" {
    # Check %files section
    grep -q '/etc/dnf/libdnf5-plugins/actions.d/snapper.actions' "$SPECS/maqui-snapshots.spec" || { echo "maqui-snapshots missing snapper.actions in %files"; exit 1; }
}

@test "maqui-snapshots %post checks findmnt FSTYPE btrfs" {
    grep -q 'findmnt -no FSTYPE /' "$SPECS/maqui-snapshots.spec" || { echo "maqui-snapshots %post missing findmnt check"; exit 1; }
    grep -q 'btrfs' "$SPECS/maqui-snapshots.spec" || { echo "maqui-snapshots %post missing btrfs check"; exit 1; }
}

@test "snapper.actions source exists in SOURCES" {
    [ -f "$SOURCES/snapper.actions" ] || { echo "SOURCES/snapper.actions missing"; exit 1; }
}

# ============================================================================
# 3. fwupd specs
# ============================================================================

FWUPD_SPECS=(
    "libusb.spec"
    "libxmlb.spec"
    "libjcat.spec"
    "fwupd-efi.spec"
    "fwupd.spec"
)

@test "every fwupd spec exists" {
    for spec in "${FWUPD_SPECS[@]}"; do
        [ -f "$SPECS/$spec" ] || { echo "Missing $spec"; exit 1; }
    done
}

@test "every fwupd spec parses with rpmspec -P" {
    for spec in "${FWUPD_SPECS[@]}"; do
        rpmspec -P "$SPECS/$spec" >/dev/null 2>&1 || { echo "Failed to parse $spec"; exit 1; }
    done
}

@test "every fwupd spec has Release 1.m264" {
    for spec in "${FWUPD_SPECS[@]}"; do
        rel=$(rpmspec -q --qf '%{RELEASE}\n' "$SPECS/$spec" | head -1)
        [[ "$rel" == "1.m264" ]] || { echo "$spec Release is $rel, expected 1.m264"; exit 1; }
    done
}

@test "no raw rc-update in any fwupd spec" {
    for spec in "${FWUPD_SPECS[@]}"; do
        ! grep -q 'rc-update' "$SPECS/$spec" || { echo "rc-update found in $spec"; exit 1; }
    done
}

@test "fwupd spec enables LVFS remote" {
    grep -q 'LVFS' "$SPECS/fwupd.spec" || { echo "fwupd.spec missing LVFS remote enable"; exit 1; }
}

@test "fwupd spec is dbus-activated" {
    grep -q 'dbus' "$SPECS/fwupd.spec" || { echo "fwupd.spec missing dbus activation"; exit 1; }
}

# ============================================================================
# 4. Secure Boot specs
# ============================================================================

@test "shim spec exists" {
    [ -f "$SPECS/shim.spec" ] || { echo "Missing shim.spec"; exit 1; }
}

@test "shim spec parses with rpmspec -P" {
    rpmspec -P "$SPECS/shim.spec" >/dev/null 2>&1 || { echo "Failed to parse shim.spec"; exit 1; }
}

@test "shim spec has Release 1.m264" {
    rel=$(rpmspec -q --qf '%{RELEASE}\n' "$SPECS/shim.spec" | head -1)
    [[ "$rel" == "1.m264" ]] || { echo "shim.spec Release is $rel, expected 1.m264"; exit 1; }
}

@test "shim spec has no signing step" {
    ! grep -q 'sbsign' "$SPECS/shim.spec" || { echo "shim.spec contains sbsign (should be unsigned)"; exit 1; }
    ! grep -q 'pesign' "$SPECS/shim.spec" || { echo "shim.spec contains pesign (should be unsigned)"; exit 1; }
}

# ============================================================================
# 5. comps.xml tests
# ============================================================================

@test "comps.xml has five new desktop groups in order xfce, mate, lxqt, cinnamon, gnome" {
    [ -f "$IMAGES/comps/comps.xml" ] || { echo "comps.xml missing"; exit 1; }
    
    # Check all five groups exist
    for grp in maqui-desktop-xfce maqui-desktop-mate maqui-desktop-lxqt maqui-desktop-cinnamon maqui-desktop-gnome; do
        grep -q "<id>$grp</id>" "$IMAGES/comps/comps.xml" || { echo "Missing group $grp in comps.xml"; exit 1; }
    done
    
    # Check order - xfce first, gnome last
    xfce_line=$(grep -n '<id>maqui-desktop-xfce</id>' "$IMAGES/comps/comps.xml" | cut -d: -f1)
    mate_line=$(grep -n '<id>maqui-desktop-mate</id>' "$IMAGES/comps/comps.xml" | cut -d: -f1)
    lxqt_line=$(grep -n '<id>maqui-desktop-lxqt</id>' "$IMAGES/comps/comps.xml" | cut -d: -f1)
    cinnamon_line=$(grep -n '<id>maqui-desktop-cinnamon</id>' "$IMAGES/comps/comps.xml" | cut -d: -f1)
    gnome_line=$(grep -n '<id>maqui-desktop-gnome</id>' "$IMAGES/comps/comps.xml" | cut -d: -f1)
    
    [ "$xfce_line" -lt "$mate_line" ] || { echo "xfce not before mate"; exit 1; }
    [ "$mate_line" -lt "$lxqt_line" ] || { echo "mate not before lxqt"; exit 1; }
    [ "$lxqt_line" -lt "$cinnamon_line" ] || { echo "lxqt not before cinnamon"; exit 1; }
    [ "$cinnamon_line" -lt "$gnome_line" ] || { echo "cinnamon not before gnome"; exit 1; }
}

@test "comps.xml has maqui-flatpak group" {
    grep -q '<id>maqui-flatpak</id>' "$IMAGES/comps/comps.xml" || { echo "maqui-flatpak group missing"; exit 1; }
}

@test "comps.xml has maqui-snapshots group" {
    grep -q '<id>maqui-snapshots</id>' "$IMAGES/comps/comps.xml" || { echo "maqui-snapshots group missing"; exit 1; }
}

@test "comps.xml has maqui-fwupd group" {
    grep -q '<id>maqui-fwupd</id>' "$IMAGES/comps/comps.xml" || { echo "maqui-fwupd group missing"; exit 1; }
}

# ============================================================================
# 6. netinstall.yaml tests
# ============================================================================

@test "netinstall.yaml has five desktop groups in order xfce, mate, lxqt, cinnamon, gnome" {
    [ -f "$SOURCES/calamares/netinstall.yaml" ] || { echo "netinstall.yaml missing"; exit 1; }
    
    # Check all five groups exist
    for grp in maqui-desktop-xfce maqui-desktop-mate maqui-desktop-lxqt maqui-desktop-cinnamon maqui-desktop-gnome; do
        grep -q "@$grp" "$SOURCES/calamares/netinstall.yaml" || { echo "Missing @$grp in netinstall.yaml"; exit 1; }
    done
    
    # Check order
    xfce_line=$(grep -n '@maqui-desktop-xfce' "$SOURCES/calamares/netinstall.yaml" | cut -d: -f1)
    mate_line=$(grep -n '@maqui-desktop-mate' "$SOURCES/calamares/netinstall.yaml" | cut -d: -f1)
    lxqt_line=$(grep -n '@maqui-desktop-lxqt' "$SOURCES/calamares/netinstall.yaml" | cut -d: -f1)
    cinnamon_line=$(grep -n '@maqui-desktop-cinnamon' "$SOURCES/calamares/netinstall.yaml" | cut -d: -f1)
    gnome_line=$(grep -n '@maqui-desktop-gnome' "$SOURCES/calamares/netinstall.yaml" | cut -d: -f1)
    
    [ "$xfce_line" -lt "$mate_line" ] || { echo "xfce not before mate"; exit 1; }
    [ "$mate_line" -lt "$lxqt_line" ] || { echo "mate not before lxqt"; exit 1; }
    [ "$lxqt_line" -lt "$cinnamon_line" ] || { echo "lxqt not before cinnamon"; exit 1; }
    [ "$cinnamon_line" -lt "$gnome_line" ] || { echo "cinnamon not before gnome"; exit 1; }
}

@test "netinstall.yaml has option groups" {
    grep -q '@maqui-flatpak' "$SOURCES/calamares/netinstall.yaml" || { echo "Missing @maqui-flatpak"; exit 1; }
    grep -q '@maqui-snapshots' "$SOURCES/calamares/netinstall.yaml" || { echo "Missing @maqui-snapshots"; exit 1; }
    grep -q '@maqui-fwupd' "$SOURCES/calamares/netinstall.yaml" || { echo "Missing @maqui-fwupd"; exit 1; }
}

@test "every @group in netinstall.yaml exists in comps.xml" {
    [ -f "$SOURCES/calamares/netinstall.yaml" ] || { echo "netinstall.yaml missing"; exit 1; }
    [ -f "$IMAGES/comps/comps.xml" ] || { echo "comps.xml missing"; exit 1; }

    # Extract all @group names from netinstall.yaml
    groups=$(grep -oE '@maqui-[a-z-]+' "$SOURCES/calamares/netinstall.yaml" | sort -u)
    for g in $groups; do
        gid="${g#@}"
        grep -q "<id>$gid</id>" "$IMAGES/comps/comps.xml" || { echo "Group $gid from netinstall.yaml not found in comps.xml"; exit 1; }
    done
}

# ============================================================================
# 7. docs/secure-boot.md tests
# ============================================================================

@test "docs/secure-boot.md exists" {
    [ -f "$ROOT/docs/secure-boot.md" ] || { echo "docs/secure-boot.md missing"; exit 1; }
}

@test "docs/secure-boot.md mentions shim-review" {
    grep -q 'shim-review' "$ROOT/docs/secure-boot.md" || { echo "docs/secure-boot.md missing shim-review reference"; exit 1; }
    grep -q 'github.com/rhboot/shim-review' "$ROOT/docs/secure-boot.md" || { echo "docs/secure-boot.md missing shim-review URL"; exit 1; }
}

@test "docs/secure-boot.md mentions -signed package pattern" {
    grep -q 'linux-signed' "$ROOT/docs/secure-boot.md" || { echo "docs/secure-boot.md missing linux-signed reference"; exit 1; }
    grep -q 'grub-efi-signed' "$ROOT/docs/secure-boot.md" || { echo "docs/secure-boot.md missing grub-efi-signed reference"; exit 1; }
}

@test "docs/secure-boot.md mentions mokutil --import" {
    grep -q 'mokutil --import' "$ROOT/docs/secure-boot.md" || { echo "docs/secure-boot.md missing mokutil --import"; exit 1; }
}

@test "docs/secure-boot.md mentions libdnf5 WITH_PLUGIN_ACTIONS=ON" {
    grep -q 'WITH_PLUGIN_ACTIONS=ON' "$ROOT/docs/secure-boot.md" || { echo "docs/secure-boot.md missing libdnf5 WITH_PLUGIN_ACTIONS=ON"; exit 1; }
}

# ============================================================================
# 8. Run mql lint spec and docs
# ============================================================================

@test "mql lint spec passes" {
    cd "$ROOT"
    ./mql lint spec || { echo "mql lint spec failed"; exit 1; }
}

@test "mql lint docs passes" {
    cd "$ROOT"
    ./mql lint docs || { echo "mql lint docs failed"; exit 1; }
}