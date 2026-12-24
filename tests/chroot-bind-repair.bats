#!/usr/bin/env bats

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    export MQL_ROOTFS="$BATS_TEST_TMPDIR/rootfs"
    export MQL_PROJECT_ROOT="$ROOT"
    export CALLS="$BATS_TEST_TMPDIR/calls"
    export WORKSPACE_SRC="$BATS_TEST_TMPDIR/workspace"
    mkdir -p "$WORKSPACE_SRC"
    mkdir -p "$MQL_ROOTFS"
    : >"$CALLS"
}

run_mount() {
    bash -c '
        source "'"$ROOT"'/lib/chroot.sh"
        find_sudo() { echo sudo_stub; }
        sudo_stub() { printf "%s\n" "$*" >>"$CALLS"; }
        mountpoint() { [[ ${IS_MOUNTED:-} == 1 ]]; }
        findmnt() { printf "/dev/sda1[/stale/path]\n"; }
        mql_mount_missing sudo_stub --bind "'"$WORKSPACE_SRC"'" "'"$MQL_ROOTFS"'"
    '
}

@test "a bind mount with the right source is left alone" {
    export IS_MOUNTED=1
    run bash -c '
        source "'"$ROOT"'/lib/chroot.sh"
        find_sudo() { echo sudo_stub; }
        sudo_stub() { printf "%s\n" "$*" >>"'"$CALLS"'"; }
        mountpoint() { return 0; }
        findmnt() { printf "/dev/sda1[%s]\\n" "'"$WORKSPACE_SRC"'"; }
        mql_mount_missing sudo_stub --bind "'"$WORKSPACE_SRC"'" "'"$MQL_ROOTFS"'"
    '
    [ "$status" -eq 0 ]
    [ ! -s "$CALLS" ]
}

@test "a bind mount with a stale source is replaced" {
    export IS_MOUNTED=1
    run bash -c '
        source "'"$ROOT"'/lib/chroot.sh"
        find_sudo() { echo sudo_stub; }
        sudo_stub() { printf "%s\n" "$*" >>"'"$CALLS"'"; }
        mountpoint() { return 0; }
        findmnt() { printf "/dev/sda1[/stale/path]\n"; }
        mql_mount_missing sudo_stub --bind "'"$WORKSPACE_SRC"'" "'"$MQL_ROOTFS"'"
    '
    [ "$status" -eq 0 ]
    grep -q "umount -l -- $MQL_ROOTFS" "$CALLS"
    grep -q "mount --bind $WORKSPACE_SRC $MQL_ROOTFS" "$CALLS"
}
