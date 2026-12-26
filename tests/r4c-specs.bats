#!/usr/bin/env bats
# R4c Flatpak, Snapshots, fwupd, Secure Boot, Desktop groups spec tests

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    PACKAGES="$ROOT/packages"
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
        [ -f "$PACKAGES/${spec%.spec}/$spec" ] || { echo "Missing $spec"; exit 1; }
    done
}

@test "every Flatpak spec parses with rpmspec -P" {
    for spec in "${FLATPAK_SPECS[@]}"; do
        rpmspec -P "$PACKAGES/${spec%.spec}/$spec" >/dev/null 2>&1 || { echo "Failed to parse $spec"; exit 1; }
    done
}

@test "every Flatpak spec has Release 1.m264" {
    for spec in "${FLATPAK_SPECS[@]}"; do
        rel=$(rpmspec -q --qf '%{RELEASE}\n' "$PACKAGES/${spec%.spec}/$spec" | head -1)
        [[ "$rel" == "1.m264" ]] || { echo "$spec Release is $rel, expected 1.m264"; exit 1; }
    done
}

@test "no raw rc-update in any Flatpak spec" {
    for spec in "${FLATPAK_SPECS[@]}"; do
        ! grep -q 'rc-update' "$PACKAGES/${spec%.spec}/$spec" || { echo "rc-update found in $spec"; exit 1; }
    done
}

@test "maqui-flathub spec is noarch" {
    arch=$(rpmspec -q --qf '%{ARCH}\n' "$PACKAGES/maqui-flathub/maqui-flathub.spec" | head -1)
    [[ "$arch" == "noarch" ]] || { echo "maqui-flathub arch is $arch, expected noarch"; exit 1; }
}

@test "maqui-flathub %post has flatpak remote-add with || :" {
    grep -q 'flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo || :' "$PACKAGES/maqui-flathub/maqui-flathub.spec" || { echo "maqui-flathub %post missing required remote-add line"; exit 1; }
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
        [ -f "$PACKAGES/${spec%.spec}/$spec" ] || { echo "Missing $spec"; exit 1; }
    done
}

@test "every Snapshot spec parses with rpmspec -P" {
    for spec in "${SNAPSHOT_SPECS[@]}"; do
        rpmspec -P "$PACKAGES/${spec%.spec}/$spec" >/dev/null 2>&1 || { echo "Failed to parse $spec"; exit 1; }
    done
}

@test "every Snapshot spec has Release 1.m264" {
    for spec in "${SNAPSHOT_SPECS[@]}"; do
        rel=$(rpmspec -q --qf '%{RELEASE}\n' "$PACKAGES/${spec%.spec}/$spec" | head -1)
        [[ "$rel" == "1.m264" ]] || { echo "$spec Release is $rel, expected 1.m264"; exit 1; }
    done
}

@test "no raw rc-update in any Snapshot spec" {
    for spec in "${SNAPSHOT_SPECS[@]}"; do
        ! grep -q 'rc-update' "$PACKAGES/${spec%.spec}/$spec" || { echo "rc-update found in $spec"; exit 1; }
    done
}

@test "maqui-snapshots spec is noarch" {
    arch=$(rpmspec -q --qf '%{ARCH}\n' "$PACKAGES/maqui-snapshots/maqui-snapshots.spec" | head -1)
    [[ "$arch" == "noarch" ]] || { echo "maqui-snapshots arch is $arch, expected noarch"; exit 1; }
}

@test "maqui-snapshots ships /etc/dnf/libdnf5-plugins/actions.d/snapper.actions" {
    # Check %files section
    grep -q '/etc/dnf/libdnf5-plugins/actions.d/snapper.actions' "$PACKAGES/maqui-snapshots/maqui-snapshots.spec" || { echo "maqui-snapshots missing snapper.actions in %files"; exit 1; }
}

@test "maqui-snapshots %post checks findmnt FSTYPE btrfs" {
    grep -q 'findmnt -no FSTYPE /' "$PACKAGES/maqui-snapshots/maqui-snapshots.spec" || { echo "maqui-snapshots %post missing findmnt check"; exit 1; }
    grep -q 'btrfs' "$PACKAGES/maqui-snapshots/maqui-snapshots.spec" || { echo "maqui-snapshots %post missing btrfs check"; exit 1; }
}

@test "snapper.actions source exists in package sources" {
    [ -f "$PACKAGES/maqui-snapshots/sources/snapper.actions" ] || { echo "packages/maqui-snapshots/sources/snapper.actions missing"; exit 1; }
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
        [ -f "$PACKAGES/${spec%.spec}/$spec" ] || { echo "Missing $spec"; exit 1; }
    done
}

@test "every fwupd spec parses with rpmspec -P" {
    for spec in "${FWUPD_SPECS[@]}"; do
        rpmspec -P "$PACKAGES/${spec%.spec}/$spec" >/dev/null 2>&1 || { echo "Failed to parse $spec"; exit 1; }
    done
}

@test "every fwupd spec has Release 1.m264" {
    for spec in "${FWUPD_SPECS[@]}"; do
        rel=$(rpmspec -q --qf '%{RELEASE}\n' "$PACKAGES/${spec%.spec}/$spec" | head -1)
        [[ "$rel" == "1.m264" ]] || { echo "$spec Release is $rel, expected 1.m264"; exit 1; }
    done
}

@test "no raw rc-update in any fwupd spec" {
    for spec in "${FWUPD_SPECS[@]}"; do
        ! grep -q 'rc-update' "$PACKAGES/${spec%.spec}/$spec" || { echo "rc-update found in $spec"; exit 1; }
    done
}

@test "fwupd spec enables LVFS remote" {
    grep -q 'LVFS' "$PACKAGES/fwupd/fwupd.spec" || { echo "fwupd.spec missing LVFS remote enable"; exit 1; }
}

@test "fwupd spec is dbus-activated" {
    grep -q 'dbus' "$PACKAGES/fwupd/fwupd.spec" || { echo "fwupd.spec missing dbus activation"; exit 1; }
}

# ============================================================================
# 4. Secure Boot specs
# ============================================================================

@test "shim spec exists" {
    [ -f "$PACKAGES/shim/shim.spec" ] || { echo "Missing shim.spec"; exit 1; }
}

@test "shim spec parses with rpmspec -P" {
    rpmspec -P "$PACKAGES/shim/shim.spec" >/dev/null 2>&1 || { echo "Failed to parse shim.spec"; exit 1; }
}

@test "shim spec has Release 1.m264" {
    rel=$(rpmspec -q --qf '%{RELEASE}\n' "$PACKAGES/shim/shim.spec" | head -1)
    [[ "$rel" == "1.m264" ]] || { echo "shim.spec Release is $rel, expected 1.m264"; exit 1; }
}

@test "shim spec has no signing step" {
    ! grep -q 'sbsign' "$PACKAGES/shim/shim.spec" || { echo "shim.spec contains sbsign (should be unsigned)"; exit 1; }
    ! grep -q 'pesign' "$PACKAGES/shim/shim.spec" || { echo "shim.spec contains pesign (should be unsigned)"; exit 1; }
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

@test "every package listed by a Maqui group resolves to a spec in packages/" {
    local group missing=()
    for group in $(grep -oE '<id>[^<]+</id>' "$IMAGES/comps/comps.xml" | sed 's|</\?id>||g'); do
        case "$group" in
            maqui-*) ;;
            *) continue ;;
        esac
        while read -r pkg; do
            [ -z "$pkg" ] && continue
            [ -f "$PACKAGES/$pkg/$pkg.spec" ] || missing+=("$group:$pkg")
        done < <(awk -v g="$group" '
            $0 ~ "<id>" g "</id>" { ing=1; next }
            ing && /<\/group>/ { ing=0 }
            ing && /<packagereq/ { line=$0; sub(/.*<packagereq[^>]*>/, "", line); sub(/<.*/, "", line); gsub(/[[:space:]]/, "", line); if (line != "") print line }
        ' "$IMAGES/comps/comps.xml")
    done
    if (( ${#missing[@]} )); then
        printf 'unresolved group members: %s\n' "${missing[@]}"
        return 1
    fi
}

@test "the maqui-desktop-mate group lists runtime packages only" {
    local pkg
    while read -r pkg; do
        [ -z "$pkg" ] && continue
        case "$pkg" in
            *-devel|*-devel.*) echo "maqui-desktop-mate must not request $pkg"; return 1 ;;
        esac
        [ -f "$PACKAGES/$pkg/$pkg.spec" ] || { echo "no spec for $pkg"; return 1; }
    done < <(awk '
        /<id>maqui-desktop-mate<\/id>/ { ing=1; next }
        ing && /<\/group>/ { ing=0 }
        ing && /<packagereq/ { line=$0; sub(/.*<packagereq[^>]*>/, "", line); sub(/<.*/, "", line); gsub(/[[:space:]]/, "", line); if (line != "") print line }
    ' "$IMAGES/comps/comps.xml")
}

@test "the live-mate profile group reference resolves to a populated group" {
    local group members
    while read -r group; do
        [ -z "$group" ] && continue
        members=$(awk -v g="$group" '
            $0 ~ "<id>" g "</id>" { ing=1; next }
            ing && /<\/group>/ { ing=0 }
            ing && /<packagereq/ { n++ }
            END { print n+0 }
        ' "$IMAGES/comps/comps.xml")
        [ "$members" -gt 0 ] || {
            echo "@$group in live-mate.list resolves to an empty group"
            return 1
        }
    done < <(awk '$1 ~ /^@maqui-/ {print substr($1, 2)}' "$IMAGES/profiles/live-mate.list")
}

@test "every Maqui group referenced by an image profile exists in comps.xml" {
    local group profile
    for profile in "$IMAGES"/profiles/*.list; do
        while read -r group; do
            grep -Fq "<id>$group</id>" "$IMAGES/comps/comps.xml" || {
                echo "Group $group from ${profile##*/} not found in comps.xml"
                return 1
            }
        done < <(awk '$1 ~ /^@maqui-/ {print substr($1, 2)}' "$profile")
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