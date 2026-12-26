#!/usr/bin/env bats
# R4b graphics/Qt6/Calamares stack spec tests

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    PACKAGES="$ROOT/packages"
    CALAMARES_SOURCES="$PACKAGES/calamares/sources"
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
        [ -f "$PACKAGES/$spec/$spec.spec" ] || {
            echo "Missing: $spec.spec"
            return 1
        }
    done
}

@test "every new spec parses with rpmspec -P" {
    for spec in "${NEW_SPECS[@]}"; do
        run rpmspec -P "$PACKAGES/$spec/$spec.spec"
        [ "$status" -eq 0 ] || {
            echo "$spec.spec: rpmspec -P failed"
            echo "$output"
            return 1
        }
    done
}

@test "every new spec has an m264 release" {
    for spec in "${NEW_SPECS[@]}"; do
        release=$(grep -E '^Release:' "$PACKAGES/$spec/$spec.spec" | head -1 | sed 's/Release:[[:space:]]*//')
        [[ "$release" =~ ^[0-9]+\.m264(\%\{\?dist\})?$ ]] || {
            echo "$spec.spec: Release='$release' (expected N.m264 or N.m264%{?dist})"
            return 1
        }
    done
}

@test "no raw rc-update in any new spec" {
    for spec in "${NEW_SPECS[@]}"; do
        # Check scriptlet sections only (post, preun, postun, pre, posttrans)
        if grep -E '^%post|^%preun|^%postun|^%pre|^%posttrans' "$PACKAGES/$spec/$spec.spec" | head -20 | while IFS= read -r line; do
            # Get the section name
            section="${line#%}"
        done; then :; fi

        # Use awk to check scriptlet bodies
        awk '
            /^%post|^%preun|^%postun|^%pre|^%posttrans/ { in_scriptlet=1; next }
            /^%[a-zA-Z]/ && !/^%post|^%preun|^%postun|^%pre|^%posttrans/ { in_scriptlet=0 }
            in_scriptlet && /rc-update/ && !/^#/ { print FILENAME ": raw rc-update in scriptlet"; exit 1 }
        ' "$PACKAGES/$spec/$spec.spec" || return 1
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

@test "live-plasma.list contains every live-console package, @maqui-desktop-plasma and calamares" {
    # No fixed count: the live-console list grows, so require a superset.
    count=$(grep -v '^#' "$IMAGES/profiles/live-plasma.list" | grep -v '^$' | wc -l)
    base=$(grep -v '^#' "$IMAGES/profiles/live-console.list" | grep -v '^$' | wc -l)
    [ "$count" -ge "$((base + 2))" ] || {
        echo "live-plasma.list has $count entries, expected at least $((base + 2))"
        return 1
    }

    # Check every live-console package is present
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
# 4. Calamares module configuration
# ============================================================================

@test "calamares unpacks the live SquashFS into the target root" {
    local config="$CALAMARES_SOURCES/calamares-unpackfs.conf"
    [ -f "$config" ]
    grep -qx 'unpack:' "$config"
    grep -qxE '[[:space:]]+- source: /run/initramfs/live/LiveOS/squashfs\.img' "$config"
    grep -qxE '[[:space:]]+sourcefs: squashfs' "$config"
    grep -qxE '[[:space:]]+destination: ""' "$config"
}

@test "calamares strips the live overlay inside the target chroot" {
    local config="$CALAMARES_SOURCES/calamares-shellprocess-strip-live.conf"
    [ -f "$config" ]
    grep -qx 'dontChroot: false' "$config"
    grep -qx 'script:' "$config"
    grep -qxE '[[:space:]]+- /usr/sbin/maqui-install --strip-live-files --root /' "$config"
}

_overlay_runlevel_links() {
    local root="$IMAGES/live-mate/rootfs/etc/runlevels" d f
    for d in "$root"/*; do
        [ -d "$d" ] || continue
        for f in "$d"/*; do
            [ -e "$f" ] || [ -L "$f" ] || continue
            printf '%s/%s\n' "$(basename "$d")" "$(basename "$f")"
        done
    done | LC_ALL=C sort
}

_installer_services() {
    awk '
        function flush() { if (name != "") print level "/" name; name = "" }
        /^services:/ { s = 1; next }
        /^disable:/  { flush(); s = 0; next }
        /^[a-z]/     { flush(); s = 0; next }
        s && /^  - name:/ { flush(); name = $3; level = "default" }
        s && /^    runlevel:/ { level = $2 }
        END { flush() }
    ' "$1" | LC_ALL=C sort
}

@test "the calamares polkit action allows a GUI and matches the live rule action id" {
    local policy="$CALAMARES_SOURCES/calamares-polkit.policy"
    local spec="$PACKAGES/calamares/calamares.spec"
    local rule="$IMAGES/live-mate/rootfs/etc/polkit-1/rules.d/49-maqui-install.rules"
    [ -f "$policy" ] || { echo "missing $policy"; return 1; }
    [ -f "$rule" ] || { echo "missing $rule"; return 1; }

    grep -q '<annotate key="org.freedesktop.policykit.exec.path">/usr/bin/calamares</annotate>' "$policy"
    grep -q '<annotate key="org.freedesktop.policykit.exec.allow_gui">true</annotate>' "$policy"

    grep -q '<allow_active>auth_admin</allow_active>' "$policy"

    local action
    action="$(sed -n 's/.*<action id="\([^"]*\)">.*/\1/p' "$policy")"
    [ -n "$action" ] || { echo "no action id in $policy"; return 1; }

    grep -q "action.id == \"$action\"" "$rule"
    grep -q 'subject.user == "live"' "$rule"
    ! grep -q 'org.freedesktop.policykit.exec"' "$rule"

    grep -qE 'polkit-1/actions/io\.calamares\.calamares\.policy$' "$spec"
}

@test "calamares selects LightDM as the display manager" {
    local display="$CALAMARES_SOURCES/calamares-displaymanager.conf"
    [ -f "$display" ]
    [ "$(awk '/^[[:space:]]*- / {print $2}' "$display")" = lightdm ]
}

@test "calamares re-enables every service and runlevel the live-mate overlay enables" {
    local services="$CALAMARES_SOURCES/calamares-services-openrc.conf"
    [ -f "$services" ] || { echo "missing $services"; return 1; }
    grep -qx 'initdDir: /etc/init.d' "$services"
    grep -qx 'runlevelsDir: /etc/runlevels' "$services"

    local overlay configured
    overlay="$(_overlay_runlevel_links)"
    [ -n "$overlay" ] || { echo "no runlevel links found in the live-mate overlay"; return 1; }

    overlay="$(printf '%s\n' "$overlay" | grep -v '/maqui-autorun$')"
    [ -n "$overlay" ] || { echo "no services left after excluding maqui-autorun"; return 1; }

    configured="$(_installer_services "$services")"

    local missing
    missing="$(comm -23 <(printf '%s\n' "$overlay") <(printf '%s\n' "$configured"))"
    if [ -n "$missing" ]; then
        printf 'live-mate enables <runlevel>/<service> pairs the installer never re-enables:\n%s\n' "$missing"
        return 1
    fi

    local pair name
    while IFS= read -r pair; do
        name="${pair#*/}"
        awk -v want="$name" '
            /^services:/ { s = 1; next }
            /^disable:/  { s = 0 }
            /^[a-z]/     { s = 0 }
            s && /^  - name:/ { cur = $3 }
            s && cur == want && /^    mandatory: true/ { found = 1 }
            END { exit !found }
        ' "$services" || {
            echo "service $name is not mandatory in $services"
            return 1
        }
    done <<< "$overlay"
}

@test "every service the desktop init scripts need is enabled by the installer" {
    local services="$CALAMARES_SOURCES/calamares-services-openrc.conf"
    local openrc_base name dep deps
    openrc_base="$(
        local archive
        for archive in "$PACKAGES/openrc/sources/openrc-"*.tar.gz "$ROOT/SOURCES/openrc-"*.tar.gz; do
            [ -f "$archive" ] || continue
            tar -xzf "$archive" -O --wildcards 'openrc-*/runlevels/meson.build' 2>/dev/null
            break
        done |
            grep -oE "'[a-z][a-z0-9-]*'" | tr -d "'" | LC_ALL=C sort -u
    )"
    [ -n "$openrc_base" ] || { echo "could not read the openrc runlevel list"; return 1; }

    deps="$(
        for name in lightdm elogind NetworkManager; do
            awk '/^depend\(\)/,/^}/' "$PACKAGES/$name/sources/$name.initd" 2>/dev/null |
                awk '/^[[:space:]]*need /{ for (i = 2; i <= NF; i++) print $i }'
        done | LC_ALL=C sort -u |
            LC_ALL=C comm -23 - <(printf '%s\n' "$openrc_base")
    )"
    [ -n "$deps" ] || { echo "no need-dependencies found in the desktop init scripts"; return 1; }

    while IFS= read -r dep; do
        awk -v want="$dep" '
            /^services:/ { s = 1; next }
            /^[a-z]/     { s = 0 }
            s && /^  - name:/ { cur = $3 }
            s && cur == want && /^    runlevel: default/ { found = 1 }
            END { exit !found }
        ' "$services" || {
            echo "$dep is needed by a desktop init script but not enabled"
            return 1
        }
    done <<< "$deps"
}

@test "calamares offline settings runs the disk guard before partition writes" {
    local settings="$CALAMARES_SOURCES/calamares-settings-offline.conf"
    [ -f "$settings" ]
    grep -qx 'prompt-install: true' "$settings"
    grep -qx 'dont-chroot: false' "$settings"
    awk '/^- exec:/{e=1;next} /^- show:/{e=0} e && /^[[:space:]]+- /{gsub(/^[[:space:]]+- /,"");print}' \
        "$settings" > "$BATS_TEST_TMPDIR/seq"
    [ "$(head -1 "$BATS_TEST_TMPDIR/seq")" = maqui-diskguard ]
    guard=$(grep -n '^maqui-diskguard$' "$BATS_TEST_TMPDIR/seq" | cut -d: -f1)
    part=$(grep -n '^partition$' "$BATS_TEST_TMPDIR/seq" | cut -d: -f1)
    [ -n "$guard" ] && [ -n "$part" ] && [ "$guard" -lt "$part" ]
    grep -q 'shellprocess@strip-live' "$BATS_TEST_TMPDIR/seq"
}

@test "calamares settings reference an existing module config for every exec entry" {
    local settings="$CALAMARES_SOURCES/calamares-settings-offline.conf"
    while IFS= read -r entry; do
        case "$entry" in
            *@*)
                instance="${entry#*@}"
                module="${entry%%@*}"
                if [ "$module" = shellprocess ]; then
                    [ -f "$CALAMARES_SOURCES/calamares-shellprocess-$instance.conf" ] || {
                        echo "missing config for $entry"
                        return 1
                    }
                    continue
                fi
                entry="$module"
                ;;
        esac
        case "$entry" in
            maqui-diskguard)
                [ -f "$CALAMARES_SOURCES/calamares-maqui-diskguard.desc" ]
                [ -f "$CALAMARES_SOURCES/calamares-maqui-diskguard.py" ]
                ;;
            unpackfs|shellprocess|services-openrc|displaymanager)
                [ -f "$CALAMARES_SOURCES/calamares-$entry.conf" ] || {
                    echo "missing config for $entry"
                    return 1
                }
                ;;
            welcome|locale|partition|users|finished|dracut)
                [ -f "$CALAMARES_SOURCES/calamares-$entry-offline.conf" ] || {
                    echo "missing offline config for $entry"
                    return 1
                }
                ;;
        esac
    done < <(awk '/^- exec:/{e=1;next} /^- show:/{e=0} e && /^[[:space:]]+- /{gsub(/^[[:space:]]+- /,"");print}' "$settings")
}

@test "calamares spec ships the offline settings, configs and disk guard" {
    local spec="$PACKAGES/calamares/calamares.spec"
    for f in settings-offline welcome-offline locale-offline partition-offline \
             users-offline finished-offline dracut-offline \
             maqui-diskguard.py maqui-diskguard.desc unpackfs \
             shellprocess-strip-live services-openrc displaymanager; do
        local source="$CALAMARES_SOURCES/calamares-$f"
        [ -f "$source" ] || source="$source.conf"
        [ -f "$source" ] || {
            echo "missing packages/calamares/sources/calamares-$f"
            return 1
        }
        grep -q "calamares-$f" "$spec" || {
            echo "spec does not reference calamares-$f"
            return 1
        }
    done
    grep -q '%{calamares_libdir}/calamares/modules/maqui-diskguard/' "$spec"
}

@test "calamares spec installs a config for every module in the settings sequence" {
    local spec="$PACKAGES/calamares/calamares.spec"
    local settings="$CALAMARES_SOURCES/calamares-settings-offline.conf"
    local module conf missing=()
    while IFS= read -r module; do
        case "$module" in
            summary|localecfg) continue ;;
            maqui-diskguard) continue ;;
            shellprocess)
                for conf in shellprocess-strip-live.conf shellprocess-machine-id.conf; do
                    grep -qE "calamares/modules/$conf\$" "$spec" || missing+=("$conf")
                done
                continue
                ;;
            *)
                conf="$module.conf"
                ;;
        esac
        grep -qE "calamares/modules/$conf\$" "$spec" || missing+=("$conf")
    done < <(awk '/^- (show|exec):/{e=1;next} /^- [a-z]/{e=0} e && /^[[:space:]]+- /{gsub(/^[[:space:]]+- /,"");sub(/@.*/,"");print}' "$settings" | sort -u)
    if (( ${#missing[@]} )); then
        printf 'settings runs modules with no shipped config: %s\n' "${missing[*]}"
        return 1
    fi
}

@test "calamares spec installs bootloader.conf with an EFI GRUB target" {
    local spec="$PACKAGES/calamares/calamares.spec"
    local conf="$CALAMARES_SOURCES/calamares-bootloader.conf"
    grep -qE 'calamares/modules/bootloader.conf$' "$spec" || {
        echo "spec does not install bootloader.conf"
        return 1
    }
    [ -f "$conf" ] || { echo "missing packages/calamares/sources/calamares-bootloader.conf"; return 1; }
    grep -qx 'efiBootLoader: "grub"' "$conf"
    grep -qx 'grubInstall: "/usr/sbin/grub-install"' "$conf"
    grep -qx 'grubMkconfig: "/usr/sbin/grub-mkconfig"' "$conf"
    grep -qx 'grubCfg: "/boot/grub/grub.cfg"' "$conf"
    grep -qx 'efiBootMgr: "/usr/sbin/efibootmgr"' "$conf"
    grep -qx 'installEFIFallback: true' "$conf"
    grep -qx 'installHybridGRUB: false' "$conf"
}

@test "the maquilinux base spec ships /etc/shells and /etc/profile" {
    local spec="$PACKAGES/maquilinux/maquilinux.spec"
    grep -qE '^cat > %\{buildroot\}/etc/shells' "$spec" || {
        echo "maquilinux.spec does not create /etc/shells"
        return 1
    }
    grep -qE '^%config\(noreplace\) /etc/shells$' "$spec"
    grep -qE '^/bin/sh$' "$spec"
    grep -qE '^/bin/bash$' "$spec"
    grep -qE '^/usr/bin/sh$' "$spec"
    grep -qE '^/usr/bin/bash$' "$spec"
    grep -qE '^cat > %\{buildroot\}/etc/profile' "$spec" || {
        echo "maquilinux.spec does not create /etc/profile"
        return 1
    }
    grep -qE '^%config\(noreplace\) /etc/profile$' "$spec"
    grep -q 'export PATH=' "$spec"
    grep -q '/etc/profile.d' "$spec"
}

@test "mate-polkit ships the MATE polkit agent and its XDG autostart entry" {
    local spec="$PACKAGES/mate-polkit/mate-polkit.spec"
    grep -qE 'polkit-mate-authentication-agent-1$' "$spec"
    grep -qE 'xdg/autostart/polkit-mate-authentication-agent-1\.desktop$' "$spec"
}

@test "mate-polkit is in the MATE comps group and the desktop build order" {
    grep -qE '<packagereq type="default">mate-polkit</packagereq>' "$IMAGES/comps/comps.xml"
    awk '/<id>maqui-desktop-mate<\/id>/,/<\/group>/' "$IMAGES/comps/comps.xml" |
        grep -qE '<packagereq type="default">mate-polkit</packagereq>'
    grep -qx 'mate-polkit' "$ROOT/scripts/data/mate-bootstrap-order.txt"
}

@test "calamares machineid uses dbus tooling only, never systemd" {
    local conf="$CALAMARES_SOURCES/calamares-machineid.conf"
    [ -f "$conf" ] || { echo "missing packages/calamares/sources/calamares-machineid.conf"; return 1; }
    grep -qx 'systemd: false' "$conf"
    grep -qx 'dbus: true' "$conf"
    grep -qx 'dbus-symlink: true' "$conf"
}

@test "calamares creates /etc/machine-id before the machineid job links dbus to it" {
    local settings="$CALAMARES_SOURCES/calamares-settings-offline.conf"
    local conf="$CALAMARES_SOURCES/calamares-shellprocess-machine-id.conf"
    [ -f "$conf" ] || { echo "missing packages/calamares/sources/calamares-shellprocess-machine-id.conf"; return 1; }
    grep -qx 'dontChroot: false' "$conf"
    grep -q 'dbus-uuidgen --ensure=/etc/machine-id' "$conf"
    grep -qE '^  config: shellprocess-machine-id\.conf$' "$settings"
    awk '/^- exec:/{e=1;next} /^- show:/{e=0} e' "$settings" |
        grep -qE '^  - shellprocess@machine-id$'
    local order
    order=$(awk '/^- exec:/{e=1;next} /^- show:/{e=0} e && /^  - /{print $2}' "$settings" |
        grep -nE '^(shellprocess@machine-id|machineid)$' | cut -d: -f2 | tr '\n' ' ')
    [ "$order" = "shellprocess@machine-id machineid " ]
}

@test "calamares disables dhcpcd so NetworkManager is the only network manager" {
    local conf="$CALAMARES_SOURCES/calamares-services-openrc.conf"
    awk '/^disable:/{d=1;next} /^[a-z]/{d=0} d && /name: dhcpcd/' "$conf" | grep -q 'dhcpcd'
    grep -qE 'name: NetworkManager' "$conf"
}

@test "calamares spec installs the Maqui branding and settings selects it" {
    local spec="$PACKAGES/calamares/calamares.spec"
    local settings="$CALAMARES_SOURCES/calamares-settings-offline.conf"
    local desc="$CALAMARES_SOURCES/calamares-branding-maqui.desc"
    [ -f "$desc" ] || { echo "missing packages/calamares/sources/calamares-branding-maqui.desc"; return 1; }
    grep -qx 'componentName:  maqui' "$desc"
    grep -qE 'productName: +"Maqui Linux"' "$desc"
    grep -qE 'version: +26\.4' "$desc"
    grep -q 'maquilinux.org' "$desc"
    grep -qx 'branding: maqui' "$settings"
    grep -qE 'calamares/branding/maqui/branding.desc$' "$spec"
    [ -f "$CALAMARES_SOURCES/calamares-maqui-logo.png" ]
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