#!/usr/bin/env bats

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    export MQL_ROOTFS="$BATS_TEST_TMPDIR/default"
    export DISK="$BATS_TEST_TMPDIR/selected"
    export MQL_PROJECT_ROOT="$BATS_TEST_TMPDIR/project"
    export CALLS="$BATS_TEST_TMPDIR/calls"
    mkdir -p "$MQL_PROJECT_ROOT/RPMS" "$DISK/base"
    ln -s "$ROOT/lib" "$MQL_PROJECT_ROOT/lib"
    : > "$CALLS"
    cat > "$MQL_PROJECT_ROOT/mql" <<'EOF'
#!/usr/bin/env bash
printf 'snapshot %s %s\n' "$MQL_ROOTFS" "$*" >> "$CALLS"
exit "${SNAPSHOT_STATUS:-0}"
EOF
    chmod +x "$MQL_PROJECT_ROOT/mql"
}

chroot_command() {
    bash -c '
        source "$MQL_PROJECT_ROOT/lib/chroot.sh"
        find_sudo() { echo sudo_stub; }
        sudo_stub() { "$@"; }
        date() { echo 20261213-010101; }
        mountpoint() { [[ ${ALREADY_MOUNTED:-} == 1 ]]; }
        mount() {
            printf "mount %s\n" "$*" >> "$CALLS"
            [[ ${MOUNT_FAILURE:-} != "${!#}" ]]
        }
        confirm() { echo confirm >> "$CALLS"; return 1; }
        if mql_chroot "$1" "$DISK"; then exit 0; else exit $?; fi
    ' bash "$1"
}

@test "fresh mount snapshots its explicit disk before mounting and creates missing layers" {
    run chroot_command --mount
    [ "$status" -eq 0 ]
    mapfile -t calls < "$CALLS"
    [ "${calls[0]}" = "snapshot $DISK backup snapshot create-upper mount-20261213-010101" ]
    [[ "${calls[1]}" == "mount -t overlay overlay -o lowerdir=$DISK/base,"*" $DISK/merged" ]]
    [ -d "$DISK/layers/upper" ]
    [ -d "$DISK/layers/work" ]
}

@test "a failed snapshot stops fresh mount even from a conditional caller" {
    export SNAPSHOT_STATUS=1
    run chroot_command --mount
    [ "$status" -eq 1 ]
    [ "$(< "$CALLS")" = "snapshot $DISK backup snapshot create-upper mount-20261213-010101" ]
    [ ! -e "$DISK/layers" ]
}

@test "fresh mount creates every bind source so no mount fails on a missing path" {
    run chroot_command --mount
    [ "$status" -eq 0 ]
    [ -d "$MQL_PROJECT_ROOT/RPMS" ]
    [ -d "$MQL_PROJECT_ROOT/BUILD" ]
    [ -d "$MQL_PROJECT_ROOT/BUILDROOT" ]
    [ -d "$MQL_PROJECT_ROOT/SRPMS" ]
    [ -d "$(dirname "$DISK")/snapshots" ]
    [ -d "$(dirname "$DISK")/build/layers/upper" ]
}

@test "an already mounted overlay is not snapshotted or mounted again" {
    export ALREADY_MOUNTED=1
    run chroot_command --mount
    [ "$status" -eq 0 ]
    [ ! -s "$CALLS" ]
}

@test "an overlay mount failure prevents bind mounts and retains existing upper files" {
    export MOUNT_FAILURE="$DISK/merged"
    mkdir -p "$DISK/layers/upper"
    printf 'keep\n' > "$DISK/layers/upper/sentinel"
    run chroot_command --mount
    [ "$status" -eq 1 ]
    [ "$(wc -l < "$CALLS")" -eq 2 ]
    [ "$(< "$DISK/layers/upper/sentinel")" = keep ]
}

@test "a bind mount failure prevents later mounts from a conditional caller" {
    export MOUNT_FAILURE="$DISK/merged/dev"
    run chroot_command --mount
    [ "$status" -eq 1 ]
    [ "$(wc -l < "$CALLS")" -eq 4 ]
    [[ "$(tail -n 1 "$CALLS")" == "mount --bind /dev $DISK/merged/dev" ]]
}

@test "promote snapshots the selected base before asking for confirmation" {
    run chroot_command --promote
    [ "$status" -eq 1 ]
    [ "$(< "$CALLS")" = "snapshot $DISK backup snapshot create pre-promote"$'\nconfirm' ]
}

@test "a failed promote snapshot prevents prompting and mutations" {
    export SNAPSHOT_STATUS=1
    run chroot_command --promote
    [ "$status" -eq 1 ]
    [ "$(< "$CALLS")" = "snapshot $DISK backup snapshot create pre-promote" ]
}
