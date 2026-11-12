#!/usr/bin/env bats
# Tests for lib/image-services.sh: declarative boot-service enablement for
# images, driven by images/services/<init>.list. Offline and deterministic:
# every check works on fake rootfs trees under $BATS_TEST_TMPDIR.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    W="$BATS_TEST_TMPDIR"
    source "$ROOT/lib/image-services.sh"
    export MQL_PROJECT_ROOT="$ROOT"
}

# mkrootfs <dir> [services...]
# Creates a fake rootfs with etc/init.d/<service> for each named service.
# Defaults to udev and dhcpcd, the services the repo list enables.
mkrootfs() {
    local dir="$1"
    shift
    local services=("$@")
    [[ ${#services[@]} -eq 0 ]] && services=(udev dhcpcd)
    mkdir -p "$dir/etc/init.d"
    local s
    for s in "${services[@]}"; do
        : > "$dir/etc/init.d/$s"
    done
}

# listdir <dir> [content...]
# Creates a fixture project root with images/services/openrc.list.
listdir() {
    local dir="$1"
    shift
    mkdir -p "$dir/images/services"
    printf '%s\n' "$@" > "$dir/images/services/openrc.list"
}

@test "apply creates relative runlevel links from the repo list" {
    local r="$W/rootfs"
    mkrootfs "$r"
    image_services_apply "$r"
    [ -L "$r/etc/runlevels/default/dhcpcd" ]
    [ "$(readlink "$r/etc/runlevels/default/dhcpcd")" = "../../init.d/dhcpcd" ]
    [ -L "$r/etc/runlevels/sysinit/udev" ]
    [ "$(readlink "$r/etc/runlevels/sysinit/udev")" = "../../init.d/udev" ]
}

@test "apply is idempotent" {
    local r="$W/rootfs"
    mkrootfs "$r"
    image_services_apply "$r"
    run image_services_apply "$r"
    [ "$status" -eq 0 ]
}

@test "apply accepts a pre-existing correct udev link" {
    local r="$W/rootfs"
    mkrootfs "$r"
    mkdir -p "$r/etc/runlevels/sysinit"
    ln -s "../../init.d/udev" "$r/etc/runlevels/sysinit/udev"
    run image_services_apply "$r"
    [ "$status" -eq 0 ]
    [ "$(readlink "$r/etc/runlevels/sysinit/udev")" = "../../init.d/udev" ]
}

@test "apply fails and names the service when init script is missing" {
    local r="$W/rootfs"
    mkrootfs "$r" udev
    run image_services_apply "$r"
    [ "$status" -ne 0 ]
    [[ "$output" == *"dhcpcd"* ]]
}

@test "comments and blank lines are ignored" {
    local f="$W/fixture"
    listdir "$f" "# comment" "" "sysinit udev" "# another" "default dhcpcd"
    local r="$W/rootfs"
    mkrootfs "$r"
    MQL_PROJECT_ROOT="$f" image_services_apply "$r"
    [ -L "$r/etc/runlevels/sysinit/udev" ]
    [ -L "$r/etc/runlevels/default/dhcpcd" ]
}

@test "a malformed line fails naming file and line" {
    local f="$W/fixture"
    listdir "$f" "sysinit udev" "default dhcpcd extra-field"
    local r="$W/rootfs"
    mkrootfs "$r"
    run env MQL_PROJECT_ROOT="$f" bash -c 'source "$1"; image_services_apply "$2"' _ "$ROOT/lib/image-services.sh" "$r"
    [ "$status" -ne 0 ]
    [[ "$output" == *"openrc.list"* ]]
    [[ "$output" == *"line 2"* ]]
}

@test "unknown init fails naming the list file and backend function" {
    local r="$W/rootfs"
    mkrootfs "$r"
    run env MQL_INIT=foo MQL_PROJECT_ROOT="$ROOT" bash -c 'source "$1"; image_services_apply "$2"' _ "$ROOT/lib/image-services.sh" "$r"
    [ "$status" -ne 0 ]
    [[ "$output" == *"images/services/foo.list"* ]]
    [[ "$output" == *"image_services_apply_foo"* ]]
}

@test "verify passes after apply" {
    local r="$W/rootfs"
    mkrootfs "$r"
    image_services_apply "$r"
    run image_services_verify "$r"
    [ "$status" -eq 0 ]
}

@test "verify fails naming the entry when a link is missing" {
    local r="$W/rootfs"
    mkrootfs "$r"
    image_services_apply "$r"
    rm -f "$r/etc/runlevels/default/dhcpcd"
    run image_services_verify "$r"
    [ "$status" -ne 0 ]
    [[ "$output" == *"dhcpcd"* ]]
}

@test "the repo service list declares udev and dhcpcd" {
    grep -qx 'sysinit udev' "$ROOT/images/services/openrc.list"
    grep -qx 'default dhcpcd' "$ROOT/images/services/openrc.list"
}

@test "mql.conf sets MQL_INIT=openrc" {
    grep -q '^MQL_INIT=openrc' "$ROOT/mql.conf"
}

@test "mql_release_rootfs applies image services" {
    grep -q 'image_services_apply' "$ROOT/lib/iso.sh"
}

@test "provision-rootfs.sh no longer calls rc-update" {
    ! grep -q 'rc-update' "$ROOT/scripts/provision-rootfs.sh"
}

@test "provision-rootfs.sh service checks pass against a fake rootfs" {
    local r="$W/rootfs"
    mkrootfs "$r"
    image_services_apply "$r"
    run env PROVISION_ROOTFS="$r" MQL_PROJECT_ROOT="$ROOT" bash "$ROOT/scripts/provision-rootfs.sh"
    [[ "$output" == *"PASS: boot service udev in sysinit runlevel"* ]]
    [[ "$output" == *"PASS: boot service dhcpcd in default runlevel"* ]]
}
