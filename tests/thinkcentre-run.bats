#!/usr/bin/env bats

setup() {
    local root="$BATS_TEST_DIRNAME/.."
    W="$BATS_TEST_TMPDIR"
    mkdir -p "$W"/{bin,stage/scripts/data,stage/SPECS,stage/SOURCES,stage/lib,private/staging/toolchain-1,work/logs,session}
    cp "$root/scripts/thinkcentre-run.sh" "$W/stage/run.sh"
    cp "$root/scripts/thinkcentre-dev-bootstrap.sh" "$W/stage/scripts/"
    cp "$root/scripts/data/mate-bootstrap-order.txt" "$W/stage/scripts/data/"
    printf 'linux-api-headers\n' >"$W/stage/scripts/data/mate-bootstrap-order.txt"
    : >"$W/stage/SPECS/linux-api-headers.spec"
    printf 'Name:           linux-api-headers\nVersion:        6.17.9\n' >"$W/stage/SPECS/linux-api-headers.spec"
    : >"$W/stage/SOURCES/RPM-GPG-KEY-maquilinux"
    : >"$W/stage/SOURCES/linux-6.17.9.tar.xz"
    mkdir -p "$W/private/staging/toolchain-1"
    : >"$W/private/staging/toolchain-1/SHA256SUMS"
    printf 'MQL_ROOTFS=/mnt/maquilinux\n' >"$W/stage/mql.conf"
    printf 'MQL_ROOTFS=/mnt/maquilinux\n' >"$W/stage/mql.local"
    : >"$W/stage/lib/common.sh"
    printf '#!/usr/bin/env bash\nexit 0\n' >"$W/stage/mql"
    printf '#!/usr/bin/env bash\nexit 0\n' >"$W/stage/scripts/build-spec.sh"
    printf '#!/usr/bin/env bash\nexit 0\n' >"$W/stage/scripts/install-spec.sh"
    chmod +x "$W/stage/mql" "$W/stage/scripts/build-spec.sh" "$W/stage/scripts/install-spec.sh"
    : >"$W/session/chain.lock"
    export MQL_SESSION_ROOT="$W/session"
    export MQL_STAGE_DIR="$W/stage"
    export MQL_BOOTSTRAP="$W/stage/scripts/thinkcentre-dev-bootstrap.sh"
    export MQL_BOOTSTRAP_ORDER="$W/stage/scripts/data/mate-bootstrap-order.txt"
    export MQL_STAGE_SPECS="$W/stage/SPECS"
    export MQL_STAGE_SOURCES="$W/stage/SOURCES"
    export MQL_PRIVATE_DIR="$W/private"
    export MQL_WORK_DIR="$W/work"
    export MQL_CHECKOUT="$W/stage"
    export MQL_LOCK_FILE="$W/session/chain.lock"
    export MQL_TOOLCHAIN_SUMS="$W/private/staging/toolchain-1/SHA256SUMS"
    export MQL_SEED_DIR="$W/work/rootfs/base"
    export MQL_PRIVATE_ROOTFS="$W/work/rootfs"
    export MQL_PRIVATE_SNAPSHOTS="$W/work/snapshots"
    export MQL_PRIVATE_REPO_DEST="$W/work/repo"
    export MQL_RUN_LOG_DIR="$W/work/logs"
    export MQL_RUN_STATE="$W/work/run-state.txt"
    export MQL_RPM_STAGE="$W/work/rpms-out"
    export MQL_EXT_MNT="$W/ext"
    mkdir -p "$W/ext"
    export CALLS="$W/calls"
    : >"$CALLS"
    SCRIPT="$W/stage/run.sh"

    cat >"$W/bin/hostname" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "${HOSTNAME_STUB:-thinkcentre}"
EOF
    cat >"$W/bin/rpm" <<'EOF'
#!/usr/bin/env bash
printf 'rpm %s\n' "$*" >>"$CALLS"
for arg; do
    [[ "$arg" == -q ]] && exit "${RPM_Q_STATUS:-1}"
done
exit 0
EOF
    cat >"$W/bin/df" <<'EOF'
#!/usr/bin/env bash
printf 'Filesystem Size Used Avail Use%% Mounted\nstub 1 0 1 0%% /\n'
EOF
    cat >"$W/bin/lsblk" <<'EOF'
#!/usr/bin/env bash
printf 'nvme0n1p3 xfs nixos\n'
[[ "${LSBLK_EXTERNAL:-0}" == 1 ]] && printf 'sdb1 ext4 maquilinux\n'
EOF
    cat >"$W/bin/mountpoint" <<'EOF'
#!/usr/bin/env bash
exit "${MOUNTPOINT_STATUS:-0}"
EOF
    cat >"$W/bin/findmnt" <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
    cat >"$W/bin/sudo" <<'EOF'
#!/usr/bin/env bash
[[ "$1" == -n ]] && shift
exec "$@"
EOF
    cat >"$W/bin/mount" <<'EOF'
#!/usr/bin/env bash
printf 'mount %s\n' "$*" >>"$CALLS"
exit "${MOUNT_STATUS:-0}"
EOF
    chmod +x "$W/bin/"*
    export PATH="$W/bin:$PATH"
}

run_script() {
    run "$SCRIPT" "$@"
}

@test "no arguments runs the setup phases in order" {
    run_script --dry-run
    [ "$status" -eq 0 ]
    local order
    order="$(printf '%s\n' "$output" | grep -o 'phase [a-z-]*' | awk '{print $2}' | paste -sd, -)"
    [ "${order%,bootstrap-chain}" = "preflight,layout,verify-seed,archive-copy,configure,build-headers" ]
}

@test "dry-run changes nothing on disk" {
    run_script --dry-run
    [ "$status" -eq 0 ]
    [ ! -e "$MQL_WORK_DIR/run-state.txt" ]
    [ ! -e "$MQL_RPM_STAGE" ]
    [ ! -e "$MQL_PRIVATE_ROOTFS" ]
}

@test "help exits 0 and documents status" {
    run_script --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"status"* ]]
}

@test "unknown argument exits 2" {
    run_script --nope
    [ "$status" -eq 2 ]
}

@test "refuses a host that is not thinkcentre" {
    export HOSTNAME_STUB=rog
    run_script --dry-run
    [ "$status" -ne 0 ]
    [[ "$output" == *"thinkcentre"* ]]
}

@test "refuses when the bootstrap script is missing" {
    rm -f "$MQL_BOOTSTRAP"
    run_script --dry-run
    [ "$status" -ne 0 ]
    [[ "$output" == *"staged inputs are incomplete"* ]]
}

@test "refuses when a pinned certificate is missing" {
    rm -f "$MQL_STAGE_SOURCES"/RPM-GPG-KEY-maquilinux*
    run_script --dry-run
    [ "$status" -ne 0 ]
    [[ "$output" == *"staged inputs are incomplete"* ]]
}

@test "refuses when the order file names a spec that is not staged" {
    printf 'linux-api-headers\nmarco\n' >"$MQL_BOOTSTRAP_ORDER"
    run_script --dry-run
    [ "$status" -ne 0 ]
    [[ "$output" == *"missing spec for order entry: marco"* ]]
}

@test "refuses when the order file is missing" {
    rm -f "$MQL_BOOTSTRAP_ORDER"
    run_script --dry-run
    [ "$status" -ne 0 ]
    [[ "$output" == *"missing order file"* ]]
}

@test "refuses when the toolchain SHA256SUMS is missing" {
    rm -f "$MQL_TOOLCHAIN_SUMS"
    run_script --dry-run
    [ "$status" -ne 0 ]
    [[ "$output" == *"toolchain SHA256SUMS"* ]]
}

@test "refuses when the staged workspace lacks mql" {
    rm -f "$MQL_CHECKOUT/mql"
    run_script --dry-run
    [ "$status" -ne 0 ]
    [[ "$output" == *"mql is missing"* ]]
}

@test "accepts mql present but not executable in dry-run and warns" {
    chmod 644 "$MQL_CHECKOUT/mql"
    run_script --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"mql is present but not executable"* ]]
    [ "$(stat -c %a "$MQL_CHECKOUT/mql")" = 644 ]
}

@test "headers_installed queries the merged root so an overlay install counts" {
    mkdir -p "$MQL_PRIVATE_ROOTFS/base" "$MQL_PRIVATE_ROOTFS/merged/usr/bin"
    cat >"$W/bin/rpm" <<'EOF'
#!/usr/bin/env bash
prev=""
for arg; do
    if [[ "$prev" == --root ]]; then root="$arg"; fi
    prev="$arg"
done
printf 'rpm root=%s args=%s\n' "$root" "$*" >>"$CALLS"
[[ "$root" == */merged ]]
EOF
    chmod +x "$W/bin/rpm"
    run_script --dry-run
    [ "$status" -eq 0 ]
    grep -q 'root=.*merged' "$CALLS"
    [[ "$output" != *"hand off linux-api-headers"* ]]
}

@test "repairs a missing executable bit on mql in a real run" {
    chmod 644 "$MQL_CHECKOUT/mql"
    cat >"$W/stage/scripts/thinkcentre-dev-bootstrap.sh" <<'EOF'
#!/usr/bin/env bash
printf 'phase=%s\n' "$2" >>"$CALLS"
EOF
    chmod +x "$W/stage/scripts/thinkcentre-dev-bootstrap.sh"
    export RPM_Q_STATUS=0
    run_script --sign-wait 1
    [ "$(stat -c %a "$MQL_CHECKOUT/mql")" = 755 ]
    [[ "$output" == *"restored mode 755 on mql"* ]]
}

@test "repairs a missing executable bit on build-spec.sh in a real run" {
    chmod 644 "$MQL_CHECKOUT/scripts/build-spec.sh"
    cat >"$W/stage/scripts/thinkcentre-dev-bootstrap.sh" <<'EOF'
#!/usr/bin/env bash
printf 'phase=%s\n' "$2" >>"$CALLS"
EOF
    chmod +x "$W/stage/scripts/thinkcentre-dev-bootstrap.sh"
    export RPM_Q_STATUS=0
    run_script --sign-wait 1
    [ "$(stat -c %a "$MQL_CHECKOUT/scripts/build-spec.sh")" = 755 ]
    [[ "$output" == *"restored mode 755 on scripts/build-spec.sh"* ]]
}

@test "refuses when the staged workspace lacks mql.local" {
    rm -f "$MQL_CHECKOUT/mql.local"
    run_script --dry-run
    [ "$status" -ne 0 ]
    [[ "$output" == *"mql.local"* ]]
}

@test "status prints the state file, inputs and a next action" {
    printf 'phase=configure\npackage=\n' >"$MQL_RUN_STATE"
    run_script status
    [ "$status" -eq 0 ]
    [[ "$output" == *"phase:      configure"* ]]
    [[ "$output" == *"next action"* ]]
    [[ "$output" == *"run:"* ]]
}

@test "status on a fresh session reports no phase yet" {
    run_script status
    [ "$status" -eq 0 ]
    [[ "$output" == *"phase:      <not started>"* ]]
}

@test "a failing phase stops with the log path and the state file" {
    printf '#!/usr/bin/env bash\nexit 7\n' >"$W/stage/scripts/thinkcentre-dev-bootstrap.sh"
    chmod +x "$W/stage/scripts/thinkcentre-dev-bootstrap.sh"
    run_script
    [ "$status" -ne 0 ]
    [[ "$output" == *"[STOP] phase failed: preflight"* ]]
    [[ "$output" == *"[STOP] log:"* ]]
    [[ "$output" == *"[STOP] state:"* ]]
    [[ "$output" == *"rerun run.sh to resume"* ]]
}

@test "every phase is invoked with --apply" {
    cat >"$W/stage/scripts/thinkcentre-dev-bootstrap.sh" <<'EOF'
#!/usr/bin/env bash
printf 'phase=%s apply=%s\n' "$2" "$3" >>"$CALLS"
EOF
    chmod +x "$W/stage/scripts/thinkcentre-dev-bootstrap.sh"
    run_script
    grep -q '^phase=' "$CALLS"
    awk '/^phase=/ && $2 != "apply=--apply" { exit 1 }' "$CALLS"
}

@test "resume skips phases recorded as done" {
    cat >"$W/stage/scripts/thinkcentre-dev-bootstrap.sh" <<'EOF'
#!/usr/bin/env bash
printf 'phase=%s\n' "$2" >>"$CALLS"
EOF
    chmod +x "$W/stage/scripts/thinkcentre-dev-bootstrap.sh"
    printf 'phase=configure\npackage=\n' >"$MQL_RUN_STATE"
    run_script
    [ -f "$CALLS" ]
    ! grep -q 'phase=preflight' "$CALLS"
    ! grep -q 'phase=layout' "$CALLS"
    ! grep -q 'phase=configure' "$CALLS"
    grep -q 'phase=build-headers' "$CALLS"
}

@test "state advances after each successful phase" {
    cat >"$W/stage/scripts/thinkcentre-dev-bootstrap.sh" <<'EOF'
#!/usr/bin/env bash
printf 'phase=%s\n' "$2" >>"$CALLS"
EOF
    chmod +x "$W/stage/scripts/thinkcentre-dev-bootstrap.sh"
    export RPM_Q_STATUS=0
    run_script
    grep -q '^phase=bootstrap-chain' "$MQL_RUN_STATE"
}

@test "waiting for a signature times out with a clear stop" {
    cat >"$W/stage/scripts/thinkcentre-dev-bootstrap.sh" <<'EOF'
#!/usr/bin/env bash
printf 'phase=%s\n' "$2" >>"$CALLS"
EOF
    chmod +x "$W/stage/scripts/thinkcentre-dev-bootstrap.sh"
    mkdir -p "$MQL_RPM_STAGE/linux-api-headers"
    run "$SCRIPT" --sign-wait 1
    [ "$status" -ne 0 ]
    [[ "$output" == *"SIGNING HANDOFF: linux-api-headers"* ]]
    [[ "$output" == *"no signed RPM provided"* ]]
}

@test "a signed RPM in place lets the install phase run" {
    cat >"$W/stage/scripts/thinkcentre-dev-bootstrap.sh" <<'EOF'
#!/usr/bin/env bash
printf 'phase=%s %s\n' "$2" "$4" >>"$CALLS"
EOF
    chmod +x "$W/stage/scripts/thinkcentre-dev-bootstrap.sh"
    mkdir -p "$MQL_RPM_STAGE/linux-api-headers"
    : >"$MQL_RPM_STAGE/linux-api-headers/linux-api-headers-6.17.9-1.m264.x86_64.rpm"
    export RPM_Q_STATUS=1
    run "$SCRIPT" --sign-wait 1
    [[ "$output" == *"SIGNING HANDOFF: linux-api-headers"* ]]
    grep -q 'phase=install-signed' "$CALLS"
}

@test "refuses when no external disk with the expected label exists" {
    export MOUNTPOINT_STATUS=1 LSBLK_EXTERNAL=0
    run_script --dry-run
    [ "$status" -ne 0 ]
    [[ "$output" == *"no ext4 disk labelled maquilinux"* ]]
}

@test "mounts the external disk when it is present but unmounted" {
    export MOUNTPOINT_STATUS=1 LSBLK_EXTERNAL=1 MQL_EXT_DEVICE=sdb1
    run_script --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"mount -t ext4 /dev/sdb1"* ]]
}

@test "refuses to mount a disk that is already mounted elsewhere" {
    export MOUNTPOINT_STATUS=1 LSBLK_EXTERNAL=1 MQL_EXT_DEVICE=sdb1
    cat >"$W/bin/findmnt" <<'EOF'
#!/usr/bin/env bash
printf '/mnt/elsewhere\n'
EOF
    chmod +x "$W/bin/findmnt"
    run_script --dry-run
    [ "$status" -ne 0 ]
    [[ "$output" == *"already mounted at /mnt/elsewhere"* ]]
}

@test "dry-run resolves spec names without an unknown-command error" {
    printf 'Name:           alpha\nVersion:        1\n' >"$MQL_STAGE_SPECS/alpha.spec"
    printf 'linux-api-headers\nalpha\n' >"$MQL_BOOTSTRAP_ORDER"
    run_script --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" != *"command not found"* ]]
    [[ "$output" == *"hand off linux-api-headers for signing"* ]]
}

@test "dry-run ends with the dry-run message, not a completion claim" {
    run_script --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"dry run complete"* ]]
    [[ "$output" != *"every ordered package is built, signed and installed"* ]]
}

@test "run.sh contains no ssh or scp usage" {
    ! grep -qE '(^|[^[:alnum:]_])(ssh|scp)([^[:alnum:]_]|$)' "$SCRIPT"
}

@test "the bootstrap script contains no ssh or scp usage" {
    ! grep -qE '(^|[^[:alnum:]_])(ssh|scp)([^[:alnum:]_]|$)' "$MQL_BOOTSTRAP"
}

@test "dry-run uses package specs and certificate without flat staging directories" {
    mkdir -p "$W/stage/packages/"{linux-api-headers,maquilinux-release}/sources
    mv "$MQL_STAGE_SPECS/linux-api-headers.spec" "$W/stage/packages/linux-api-headers/"
    mv "$MQL_STAGE_SOURCES/linux-6.17.9.tar.xz" "$W/stage/packages/linux-api-headers/sources/"
    mv "$MQL_STAGE_SOURCES/RPM-GPG-KEY-maquilinux" "$W/stage/packages/maquilinux-release/sources/"
    rmdir "$MQL_STAGE_SPECS" "$MQL_STAGE_SOURCES"
    run_script --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"dry run complete"* ]]
}

@test "dry-run checks the explicit external certificate rather than a legacy key" {
    export MQL_CERT_FILE="$W/private/pinned.asc"
    run_script --dry-run
    [ "$status" -ne 0 ]
    [[ "$output" == *"$MQL_CERT_FILE"* ]]
    : >"$MQL_CERT_FILE"
    run_script --dry-run
    [ "$status" -eq 0 ]
}
