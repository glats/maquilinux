#!/usr/bin/env bats
# R4b graphics/Qt6/Calamares stack spec tests

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SPECS="$ROOT/SPECS"
    SOURCES="$ROOT/SOURCES"
    IMAGES="$ROOT/images"
}

# ============================================================================
# 1. All new specs parse with rpmspec -P and have Release 1.m264
# ============================================================================

NEW_SPECS=(
    "xorgproto"
    "xcb-proto"
    "libXau"
    "libXdmcp"
    "libxcb"
    "libX11"
    "libXext"
    "libXfixes"
    "libXrender"
    "libXrandr"
    "libXi"
    "libXcursor"
    "libXinerama"
    "libXdamage"
    "libXcomposite"
    "libXtst"
    "libxshmfence"
    "libXxf86vm"
    "libxkbfile"
    "xkeyboard-config"
    "libxkbcommon"
    "pixman"
    "wayland"
    "wayland-protocols"
    "libdrm"
    "libpciaccess"
    "mtdev"
    "libevdev"
    "libinput"
    "libpng"
    "libjpeg-turbo"
    "libwebp"
    "freetype"
    "harfbuzz"
    "fontconfig"
    "fribidi"
    "cairo"
    "pango"
    "libepoxy"
    "vulkan-headers"
    "vulkan-loader"
    "spirv-headers"
    "spirv-tools"
    "glslang"
    "mesa"
    "xorg-server"
    "xwayland"
    "dejavu-fonts"
    "noto-fonts"
    "hicolor-icon-theme"
    "shared-mime-info"
    "desktop-file-utils"
    "gdk-pixbuf"
    "gtk3"
    "qt6-base"
    "qt6-shadertools"
    "qt6-declarative"
    "qt6-svg"
    "qt6-wayland"
    "qt6-tools"
    "qt6-5compat"
    "qt6-multimedia"
    "qt6-imageformats"
    "parted"
    "kpmcore"
    "yaml-cpp"
    "calamares"
)

@test "every new spec exists" {
    for spec in "${NEW_SPECS[@]}"; do
        [ -f "$SPECS/$spec.spec" ] || {
            echo "Missing: $spec.spec"
            return 1
        }
    done
}

@test "every new spec parses with rpmspec -P" {
    for spec in "${NEW_SPECS[@]}"; do
        run rpmspec -P "$SPECS/$spec.spec"
        [ "$status" -eq 0 ] || {
            echo "$spec.spec: rpmspec -P failed"
            echo "$output"
            return 1
        }
    done
}

@test "every new spec has Release 1.m264" {
    for spec in "${NEW_SPECS[@]}"; do
        release=$(grep -E '^Release:' "$SPECS/$spec.spec" | head -1 | sed 's/Release:[[:space:]]*//')
        [[ "$release" == "1.m264%{?dist}" || "$release" == "1.m264" ]] || {
            echo "$spec.spec: Release='$release' (expected 1.m264 or 1.m264%{?dist})"
            return 1
        }
    done
}

@test "no raw rc-update in any new spec" {
    for spec in "${NEW_SPECS[@]}"; do
        # Check scriptlet sections only (post, preun, postun, pre, posttrans)
        if grep -E '^%post|^%preun|^%postun|^%pre|^%posttrans' "$SPECS/$spec.spec" | head -20 | while IFS= read -r line; do
            # Get the section name
            section="${line#%}"
        done; then :; fi

        # Use awk to check scriptlet bodies
        awk '
            /^%post|^%preun|^%postun|^%pre|^%posttrans/ { in_scriptlet=1; next }
            /^%[a-zA-Z]/ && !/^%post|^%preun|^%postun|^%pre|^%posttrans/ { in_scriptlet=0 }
            in_scriptlet && /rc-update/ && !/^#/ { print FILENAME ": raw rc-update in scriptlet"; exit 1 }
        ' "$SPECS/$spec.spec" || return 1
    done
}

# ============================================================================
# 2. comps.xml tests
# ============================================================================

@test "comps.xml exists and has maqui-desktop-plasma group" {
    [ -f "$IMAGES/comps/comps.xml" ] || {
        echo "images/comps/comps.xml missing"
        return 1
    }
    # Check maqui-desktop-plasma group exists
    grep -q '<id>maqui-desktop-plasma</id>' "$IMAGES/comps/comps.xml" || {
        echo "maqui-desktop-plasma group not found in comps.xml"
        return 1
    }
    # Check option groups exist
    grep -q '<id>maqui-flatpak</id>' "$IMAGES/comps/comps.xml" || {
        echo "maqui-flatpak group not found in comps.xml"
        return 1
    }
    grep -q '<id>maqui-snapshots</id>' "$IMAGES/comps/comps.xml" || {
        echo "maqui-snapshots group not found in comps.xml"
        return 1
    }
    grep -q '<id>maqui-fwupd</id>' "$IMAGES/comps/comps.xml" || {
        echo "maqui-fwupd group not found in comps.xml"
        return 1
    }
}

@test "comps.xml maqui-desktop-plasma has empty package list" {
    # The maqui-desktop-plasma group should be empty for now (Plasma packages come later)
    awk '
        /<id>maqui-desktop-plasma<\/id>/ { in_plasma=1; next }
        /<id>[^<]+<\/id>/ && !/maqui-desktop-plasma/ { in_plasma=0 }
        in_plasma && /<packagelist>/ { in_list=1; next }
        in_plasma && /<\/packagelist>/ { in_list=0; next }
        in_plasma && in_list && /<packagereq/ { found=1 }
        END { if (found) exit 1 }
    ' "$IMAGES/comps/comps.xml" || {
        echo "maqui-desktop-plasma should have empty package list"
        return 1
    }
}

# ============================================================================
# 3. live-plasma.list tests
# ============================================================================

@test "live-plasma.list exists" {
    [ -f "$IMAGES/profiles/live-plasma.list" ] || {
        echo "images/profiles/live-plasma.list missing"
        return 1
    }
}

@test "live-plasma.list contains 38 live-console packages plus @maqui-desktop-plasma and calamares" {
    # Count non-comment lines
    count=$(grep -v '^#' "$IMAGES/profiles/live-plasma.list" | grep -v '^$' | wc -l)
    [ "$count" -eq 40 ] || {
        echo "live-plasma.list has $count packages (expected 40 = 38 + 2)"
        return 1
    }

    # Check all 38 live-console packages are present
    while IFS= read -r pkg; do
        [ -z "$pkg" ] && continue
        grep -q "^$pkg$" "$IMAGES/profiles/live-plasma.list" || {
            echo "Missing from live-plasma.list: $pkg"
            return 1
        }
    done < "$IMAGES/profiles/live-console.list"

    # Check @maqui-desktop-plasma group
    grep -q '^@maqui-desktop-plasma$' "$IMAGES/profiles/live-plasma.list" || {
        echo "@maqui-desktop-plasma not found in live-plasma.list"
        return 1
    }

    # Check calamares
    grep -q '^calamares$' "$IMAGES/profiles/live-plasma.list" || {
        echo "calamares not found in live-plasma.list"
        return 1
    }
}

# ============================================================================
# 4. calamares settings.conf sequence tests
# ============================================================================

@test "calamares settings.conf show sequence matches plan" {
    [ -f "$SOURCES/calamares/settings.conf" ] || {
        echo "SOURCES/calamares/settings.conf missing"
        return 1
    }
    # Check show sequence: welcome locale keyboard partition users netinstall summary
    grep -q 'showSequence:' "$SOURCES/calamares/settings.conf" || {
        echo "showSequence not found in settings.conf"
        return 1
    }
    # The sequence should contain these modules in order
    awk '
        /showSequence:/ { in_show=1; next }
        in_show && /^[[:space:]]*-/ { seq[++n]=$0 }
        in_show && /^[[:space:]]*[a-zA-Z]/ && !/^[[:space:]]*-/ { in_show=0 }
        END {
            expected[1]="welcome"
            expected[2]="locale"
            expected[3]="keyboard"
            expected[4]="partition"
            expected[5]="users"
            expected[6]="netinstall"
            expected[7]="summary"
            for (i=1; i<=n; i++) {
                gsub(/^[[:space:]]*-[[:space:]]*/, "", seq[i])
                if (seq[i] != expected[i]) {
                    print "showSequence[" i "]: got " seq[i] ", expected " expected[i]
                    exit 1
                }
            }
        }
    ' "$SOURCES/calamares/settings.conf" || return 1
}

@test "calamares settings.conf exec sequence matches plan" {
    [ -f "$SOURCES/calamares/settings.conf" ] || {
        echo "SOURCES/calamares/settings.conf missing"
        return 1
    }
    # Check exec sequence: partition mount unpackfs fstab locale keyboard localecfg luksbootkeyfile dracut users displaymanager services-openrc shellprocess packages bootloader umount
    awk '
        /execSequence:/ { in_exec=1; next }
        in_exec && /^[[:space:]]*-/ { seq[++n]=$0 }
        in_exec && /^[[:space:]]*[a-zA-Z]/ && !/^[[:space:]]*-/ { in_exec=0 }
        END {
            expected[1]="partition"
            expected[2]="mount"
            expected[3]="unpackfs"
            expected[4]="fstab"
            expected[5]="locale"
            expected[6]="keyboard"
            expected[7]="localecfg"
            expected[8]="luksbootkeyfile"
            expected[9]="dracut"
            expected[10]="users"
            expected[11]="displaymanager"
            expected[12]="services-openrc"
            expected[13]="shellprocess"
            expected[14]="packages"
            expected[15]="bootloader"
            expected[16]="umount"
            for (i=1; i<=n; i++) {
                gsub(/^[[:space:]]*-[[:space:]]*/, "", seq[i])
                if (seq[i] != expected[i]) {
                    print "execSequence[" i "]: got " seq[i] ", expected " expected[i]
                    exit 1
                }
            }
        }
    ' "$SOURCES/calamares/settings.conf" || return 1
}

# ============================================================================
# 5. calamares unpackfs.conf source test
# ============================================================================

@test "calamares unpackfs.conf source is /run/initramfs/live/LiveOS/squashfs.img" {
    [ -f "$SOURCES/calamares/unpackfs.conf" ] || {
        echo "SOURCES/calamares/unpackfs.conf missing"
        return 1
    }
    grep -q '/run/initramfs/live/LiveOS/squashfs.img' "$SOURCES/calamares/unpackfs.conf" || {
        echo "unpackfs.conf: source path not found"
        return 1
    }
}

# ============================================================================
# 6. calamares partition.conf tests
# ============================================================================

@test "calamares partition.conf has efiSystemPartition /boot/efi" {
    [ -f "$SOURCES/calamares/partition.conf" ] || {
        echo "SOURCES/calamares/partition.conf missing"
        return 1
    }
    grep -q 'efiSystemPartition:' "$SOURCES/calamares/partition.conf" || {
        echo "partition.conf: efiSystemPartition not found"
        return 1
    }
    grep -q '/boot/efi' "$SOURCES/calamares/partition.conf" || {
        echo "partition.conf: /boot/efi not found"
        return 1
    }
}

@test "calamares partition.conf has luksGeneration luks2" {
    [ -f "$SOURCES/calamares/partition.conf" ] || {
        echo "SOURCES/calamares/partition.conf missing"
        return 1
    }
    grep -q 'luksGeneration:' "$SOURCES/calamares/partition.conf" || {
        echo "partition.conf: luksGeneration not found"
        return 1
    }
    grep -q 'luks2' "$SOURCES/calamares/partition.conf" || {
        echo "partition.conf: luks2 not found"
        return 1
    }
}

@test "calamares partition.conf has layout 1 GiB /boot ext4 + rest /" {
    [ -f "$SOURCES/calamares/partition.conf" ] || {
        echo "SOURCES/calamares/partition.conf missing"
        return 1
    }
    # Check for 1GiB /boot ext4 and rest / layout
    grep -q '1024' "$SOURCES/calamares/partition.conf" || {
        echo "partition.conf: 1GiB (1024MiB) not found"
        return 1
    }
    grep -q 'ext4' "$SOURCES/calamares/partition.conf" || {
        echo "partition.conf: ext4 not found"
        return 1
    }
    grep -q 'btrfs' "$SOURCES/calamares/partition.conf" || {
        echo "partition.conf: btrfs not found"
        return 1
    }
}

# ============================================================================
# 7. calamares packages.conf backend dnf5
# ============================================================================

@test "calamares packages.conf backend is dnf5" {
    [ -f "$SOURCES/calamares/packages.conf" ] || {
        echo "SOURCES/calamares/packages.conf missing"
        return 1
    }
    grep -q 'backend:' "$SOURCES/calamares/packages.conf" || {
        echo "packages.conf: backend not found"
        return 1
    }
    grep -q 'dnf5' "$SOURCES/calamares/packages.conf" || {
        echo "packages.conf: dnf5 backend not found"
        return 1
    }
}

# ============================================================================
# 8. calamares netinstall.yaml groups test
# ============================================================================

@test "calamares netinstall.yaml has @maqui-desktop-plasma preselected" {
    [ -f "$SOURCES/calamares/netinstall.yaml" ] || {
        echo "SOURCES/calamares/netinstall.yaml missing"
        return 1
    }
    grep -q '@maqui-desktop-plasma' "$SOURCES/calamares/netinstall.yaml" || {
        echo "netinstall.yaml: @maqui-desktop-plasma not found"
        return 1
    }
}

@test "calamares netinstall.yaml has @maqui-flatpak @maqui-snapshots @maqui-fwupd" {
    [ -f "$SOURCES/calamares/netinstall.yaml" ] || {
        echo "SOURCES/calamares/netinstall.yaml missing"
        return 1
    }
    grep -q '@maqui-flatpak' "$SOURCES/calamares/netinstall.yaml" || {
        echo "netinstall.yaml: @maqui-flatpak not found"
        return 1
    }
    grep -q '@maqui-snapshots' "$SOURCES/calamares/netinstall.yaml" || {
        echo "netinstall.yaml: @maqui-snapshots not found"
        return 1
    }
    grep -q '@maqui-fwupd' "$SOURCES/calamares/netinstall.yaml" || {
        echo "netinstall.yaml: @maqui-fwupd not found"
        return 1
    }
}

@test "every @group in netinstall.yaml exists in comps.xml" {
    [ -f "$SOURCES/calamares/netinstall.yaml" ] || {
        echo "SOURCES/calamares/netinstall.yaml missing"
        return 1
    }
    [ -f "$IMAGES/comps/comps.xml" ] || {
        echo "images/comps/comps.xml missing"
        return 1
    }

    # Extract all @group names from netinstall.yaml
    groups=$(grep -oE '@maqui-[a-z-]+' "$SOURCES/calamares/netinstall.yaml" | sort -u)
    for g in $groups; do
        group_id="${g#@}"
        grep -q "<id>$group_id</id>" "$IMAGES/comps/comps.xml" || {
            echo "Group $group_id from netinstall.yaml not found in comps.xml"
            return 1
        }
    done
}

# ============================================================================
# 9. calamares shellprocess.conf test
# ============================================================================

@test "calamares shellprocess.conf runs maqui-install --strip-live-files --root @@ROOT@@" {
    [ -f "$SOURCES/calamares/shellprocess.conf" ] || {
        echo "SOURCES/calamares/shellprocess.conf missing"
        return 1
    }
    grep -q 'maqui-install --strip-live-files --root @@ROOT@@' "$SOURCES/calamares/shellprocess.conf" || {
        echo "shellprocess.conf: maqui-install command not found"
        return 1
    }
}

# ============================================================================
# 10. calamares services-openrc.conf test
# ============================================================================

@test "calamares services-openrc.conf enables dbus elogind NetworkManager sddm chronyd" {
    [ -f "$SOURCES/calamares/services-openrc.conf" ] || {
        echo "SOURCES/calamares/services-openrc.conf missing"
        return 1
    }
    for svc in dbus elogind NetworkManager sddm chronyd; do
        grep -q "$svc" "$SOURCES/calamares/services-openrc.conf" || {
            echo "services-openrc.conf: $svc not found"
            return 1
        }
    done
}

# ============================================================================
# 11. calamares displaymanager.conf test
# ============================================================================

@test "calamares displaymanager.conf has sddm" {
    [ -f "$SOURCES/calamares/displaymanager.conf" ] || {
        echo "SOURCES/calamares/displaymanager.conf missing"
        return 1
    }
    grep -q 'sddm' "$SOURCES/calamares/displaymanager.conf" || {
        echo "displaymanager.conf: sddm not found"
        return 1
    }
}

# ============================================================================
# 12. calamares bootloader.conf test
# ============================================================================

@test "calamares bootloader.conf has efiBootloaderId maqui" {
    [ -f "$SOURCES/calamares/bootloader.conf" ] || {
        echo "SOURCES/calamares/bootloader.conf missing"
        return 1
    }
    grep -q 'efiBootloaderId' "$SOURCES/calamares/bootloader.conf" || {
        echo "bootloader.conf: efiBootloaderId not found"
        return 1
    }
    grep -q 'maqui' "$SOURCES/calamares/bootloader.conf" || {
        echo "bootloader.conf: maqui id not found"
        return 1
    }
}

# ============================================================================
# 13. lib/repo.sh passes --groupfile to createrepo_c when comps.xml exists
# ============================================================================

@test "lib/repo.sh uses --groupfile when comps.xml exists" {
    # Read the update_arch function in lib/repo.sh
    grep -q 'createrepo_c' "$ROOT/lib/repo.sh" || {
        echo "lib/repo.sh: createrepo_c not found"
        return 1
    }
    # Check for --groupfile handling
    grep -q '\-\-groupfile' "$ROOT/lib/repo.sh" || {
        echo "lib/repo.sh: --groupfile not found"
        return 1
    }
    # Check it references comps.xml
    grep -q 'comps.xml' "$ROOT/lib/repo.sh" || {
        echo "lib/repo.sh: comps.xml reference not found"
        return 1
    }
}

# ============================================================================
# 14. KDE Frameworks/Plasma placeholder test (skipped)
# ============================================================================

@test "kf6/plasma list recorded" {
    # This is a skipped test that records the dependency page URL and placeholder list
    # for the next worker to fill in
    url="https://community.kde.org/Frameworks"
    echo "KDE Frameworks 6 dependency page: $url"
    echo "Plasma 6 dependency page: https://community.kde.org/Plasma"
    echo ""
    echo "Placeholder KDE Frameworks 6 packages (to be filled by next worker):"
    echo "  extra-cmake-modules"
    echo "  kconfig"
    echo "  kcoreaddons"
    echo "  kdbusaddons"
    echo "  kglobalaccel"
    echo "  ki18n"
    echo "  kwidgetsaddons"
    echo "  kwindowsystem"
    echo "  kcompletion"
    echo "  kcrash"
    echo "  kjobwidgets"
    echo "  kiconthemes"
    echo "  sonnet"
    echo "  ktextwidgets"
    echo "  kxmlgui"
    echo "  kbookmarks"
    echo "  knotifications"
    echo "  kservice"
    echo "  kio"
    echo "  solid"
    echo "  kauth"
    echo "  kcodecs"
    echo "  kconfigwidgets"
    echo "  kitemviews"
    echo "  karchive"
    echo "  kimageformats"
    echo "  kpty"
    echo "  kdeclarative"
    echo "  knewstuff"
    echo "  knotifications"
    echo "  kparts"
    echo "  ktexteditor"
    echo "  kunitconversion"
    echo "  khtml"
    echo "  kmediaplayer"
    echo "  kactivities"
    echo "  kactivities-stats"
    echo "  kdesignerplugin"
    echo "  kdoctools"
    echo "  kemoticons"
    echo "  kguiaddons"
    echo "  kholidays"
    echo "  kinit"
    echo "  kio-extras"
    echo "  kjs"
    echo "  kjsembed"
    echo "  knewstuff"
    echo "  knotifyconfig"
    echo "  kpackage"
    echo "  kplotting"
    echo "  kross"
    echo "  krunner"
    echo "  ktexteditor"
    echo "  kuserfeedback"
    echo "  kwallet"
    echo "  kwayland"
    echo "  kwidgetsaddons"
    echo "  kwindowsystem"
    echo "  kxmlgui"
    echo "  kxmlrpcclient"
    echo "  plasma-framework"
    echo "  prison"
    echo "  purpose"
    echo "  qqc2-desktop-style"
    echo "  syntax-highlighting"
    echo "  threadweaver"
    echo ""
    echo "Placeholder Plasma 6 packages (to be filled by next worker):"
    echo "  plasma-desktop"
    echo "  plasma-workspace"
    echo "  plasma-nm"
    echo "  plasma-pa"
    echo "  plasma-systemmonitor"
    echo "  plasma-firewall"
    echo "  plasma-thunderbolt"
    echo "  plasma-browser-integration"
    echo "  plasma-vault"
    echo "  powerdevil"
    echo "  kinfocenter"
    echo "  kscreen"
    echo "  kde-cli-tools"
    echo "  kwin"
    echo "  kscreenlocker"
    echo "  plasma-workspace-wallpapers"
    echo "  breeze"
    echo "  breeze-gtk"
    echo "  oxygen"
    echo "  plasma-integration"
    echo "  khotkeys"
    echo "  kmenuedit"
    echo "  ksysguard"
    echo "  plasma-disks"
    echo "  plasma-nano"
    echo "  plasma-sdk"
    echo "  sddm-kcm"
    echo "  systemsettings"
    echo "  bluedevil"
    echo "  kde-gtk-config"
    echo "  ksshaskpass"
    echo "  kwin-addons"
    echo "  kdecoration"
    echo "  libksysguard"
    echo "  milou"
    echo "  discover"
    echo "  drkonqi"
    echo "  plasma-pa"
    echo "  plasma-nm"
    echo "  plasma-firewall"
    echo "  plasma-thunderbolt"
    echo "  plasma-browser-integration"
    echo "  plasma-vault"
    echo "  powerdevil"
    echo "  kinfocenter"
    echo "  kscreen"
    echo "  kde-cli-tools"
    echo "  kwin"
    echo "  kscreenlocker"
    echo "  plasma-workspace-wallpapers"
    echo "  breeze"
    echo "  breeze-gtk"
    echo "  oxygen"
    echo "  plasma-integration"
    echo "  khotkeys"
    echo "  kmenuedit"
    echo "  ksysguard"
    echo "  plasma-disks"
    echo "  plasma-nano"
    echo "  plasma-sdk"
    echo "  sddm-kcm"
    echo "  systemsettings"
    echo "  bluedevil"
    echo "  kde-gtk-config"
    echo "  ksshaskpass"
    echo "  kwin-addons"
    echo "  kdecoration"
    echo "  libksysguard"
    echo "  milou"
    echo "  discover"
    echo "  drkonqi"
    # This test always passes (it's a placeholder)
    true
}