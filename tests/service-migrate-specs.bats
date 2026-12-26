#!/usr/bin/env bats
# Tests for the migration of spec service handling to the %maqui_service_*
# scriptlet macros (OpenRC backend).
#
# Rule: a spec never calls rc-update or rc-service directly. Specs that own
# an OpenRC service use the macros shipped by maquilinux-macros instead, so
# the init system stays swappable by a fork.
#
# Prose is ignored while looking for direct calls: comment lines, the
# %description block and the %changelog block describe the package, they do
# not run anything.
#
# Text-only checks, so they run without rpm on any host.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    PACKAGES="$ROOT/packages"
    export MQL_RELEASEVER=26.4
}

# RPM section headers. The name must be followed by the end of the line or
# by a space, so %post does not match %postun and %maqui_service_enable is
# not mistaken for a header.
SECTIONS='^%(description|prep|build|install|check|clean|pre|post|preun|postun|pretrans|posttrans|files|changelog|package|triggerin|triggerun|triggerpostun|verifyscript|sepolicy|setup|conf)([^a-zA-Z_]|$)'

# code <file>: prints the spec without comment lines, without the
# %description text and without the %changelog text, so only the parts that
# can act at build or install time are left.
code() {
    awk -v sections="$SECTIONS" '
        /^%description/ { in_description = 1; next }
        in_description {
            if ($0 ~ sections) { in_description = 0 }
            else next
        }
        /^%changelog/ { in_changelog = 1; next }
        in_changelog { next }
        /^[[:space:]]*#/ { next }
        { print }
    ' "$1"
}

# section_body <file> <section>: prints the body of one spec section.
section_body() {
    awk -v sections="$SECTIONS" -v want="$2" '
        $0 ~ ("^%" want "([^a-zA-Z_]|$)") { inside = 1; next }
        inside {
            if ($0 ~ sections) { exit }
            print
        }
    ' "$1"
}

# uses_service_macro <file>: succeeds when the spec calls a %maqui_service_*
# macro somewhere in its executable content.
uses_service_macro() {
    code "$1" | grep -qE '%maqui_service_(enable|disable|restart)'
}

@test "no spec calls rc-update or rc-service directly" {
    local spec name found offenders=""
    for spec in "$PACKAGES"/*/*.spec; do
        name="$(basename "$spec")"
        # The macros package documents the tools it replaces; it is the
        # single place allowed to name them.
        [ "$name" = "maquilinux-macros.spec" ] && continue
        found="$(code "$spec" \
            | grep -nE '(^|[^a-zA-Z0-9_-])(rc-update|rc-service)([^a-zA-Z0-9_-]|$)' \
            || true)"
        if [ -n "$found" ]; then
            offenders="$offenders$name:"$'\n'"$found"$'\n'
        fi
    done
    [ -z "$offenders" ] || {
        echo "specs calling rc-update or rc-service directly:"
        echo "$offenders"
        return 1
    }
}

@test "maquilinux-release enables dhcpcd through the service macro" {
    local body
    body="$(section_body "$PACKAGES/maquilinux-release/maquilinux-release.spec" post)"
    [[ "$body" == *"%maqui_service_enable dhcpcd"* ]] || {
        echo "maquilinux-release.spec %post does not enable dhcpcd through the macro"
        return 1
    }
}

@test "dhcpcd disables its service on erase and restarts it on upgrade" {
    local preun postun
    preun="$(section_body "$PACKAGES/dhcpcd/dhcpcd.spec" preun)"
    postun="$(section_body "$PACKAGES/dhcpcd/dhcpcd.spec" postun)"
    [[ "$preun" == *"%maqui_service_disable dhcpcd"* ]] || {
        echo "dhcpcd.spec %preun does not disable dhcpcd through the macro"
        return 1
    }
    [[ "$postun" == *"%maqui_service_restart dhcpcd"* ]] || {
        echo "dhcpcd.spec %postun does not restart dhcpcd through the macro"
        return 1
    }
}

@test "udev restarts its service on upgrade" {
    local postun
    postun="$(section_body "$PACKAGES/udev/udev.spec" postun)"
    [[ "$postun" == *"%maqui_service_restart udev"* ]] || {
        echo "udev.spec %postun does not restart udev through the macro"
        return 1
    }
}

@test "every spec using a service macro requires the macros package" {
    local spec name missing=""
    for spec in "$PACKAGES"/*/*.spec; do
        name="$(basename "$spec")"
        uses_service_macro "$spec" || continue
        grep -qE '^BuildRequires:[[:space:]]*maquilinux-macros([[:space:]]|$)' "$spec" \
            || missing="$missing$name"$'\n'
    done
    [ -z "$missing" ] || {
        echo "specs calling a service macro without BuildRequires: maquilinux-macros:"
        echo "$missing"
        return 1
    }
}
