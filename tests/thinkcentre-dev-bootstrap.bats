#!/usr/bin/env bats

setup() {
    local root="$BATS_TEST_DIRNAME/.."
    W="$BATS_TEST_TMPDIR"
    mkdir -p "$W"/{bin,scripts/data,SPECS,session,ext,private/checkout,private/rootfs}
    cp "$root/scripts/thinkcentre-dev-bootstrap.sh" "$W/scripts/"
    cp "$root/scripts/data/mate-bootstrap-order.txt" "$W/scripts/data/"
    touch "$W/SPECS/linux-api-headers.spec" "$W/SPECS/alpha.spec" "$W/SPECS/beta.spec"
    printf 'Name:           alpha\nBuildRequires:  dep-a\n' >"$W/SPECS/alpha.spec"
    printf 'Name:           beta\n' >"$W/SPECS/beta.spec"
    : >"$W/session/chain.lock"
    : >"$W/private/cert.asc"
    export MQL_SESSION_ROOT="$W/session"
    export MQL_EXT_MNT="$W/ext"
    export MQL_PRIVATE_DIR="$W/private"
    export MQL_WORK_DIR="$W/ext/dev-private-mate"
    export MQL_CHECKOUT="$W/private/checkout"
    export MQL_LOCK_FILE="$W/session/chain.lock"
    export MQL_CERT_FILE="$W/private/cert.asc"
    export MQL_SEED_DIR="$W/ext/dev-private-mate/rootfs/base"
    export MQL_PRIVATE_ROOTFS="$W/ext/dev-private-mate/rootfs"
    export MQL_PRIVATE_SNAPSHOTS="$W/ext/dev-private-mate/snapshots"
    export MQL_PRIVATE_REPO_DEST="$W/ext/dev-private-mate/repo"
    export MQL_BOOTSTRAP_LOG_DIR="$W/ext/dev-private-mate/logs"
    export MQL_BOOTSTRAP_ORDER="$W/order.txt"
    printf 'alpha\nbeta\n' >"$W/order.txt"
    export CALLS="$W/calls"
    : >"$CALLS"
    SCRIPT="$W/scripts/thinkcentre-dev-bootstrap.sh"

    cat >"$W/bin/hostname" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "${HOSTNAME_STUB:-thinkcentre}"
EOF
    cat >"$W/bin/findmnt" <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
    cat >"$W/bin/findmnt" <<'EOF'
#!/usr/bin/env bash
[[ "$1" == -R ]] && exit 1
field="" target=""
while (($#)); do
    case "$1" in
        -o) field="$2"; shift 2 ;;
        --target) target="$2"; shift 2 ;;
        *) shift ;;
    esac
done
case "$field" in
    FSTYPE) printf '%s\n' "${FSTYPE_STUB:-ext4}" ;;
    TARGET) [[ "$target" == "$MQL_EXT_MNT" ]] && printf '%s\n' "$MQL_EXT_MNT" || printf '/\n' ;;
    OPTIONS) printf 'rw,relatime\n' ;;
esac
EOF
    cat >"$W/bin/df" <<'EOF'
#!/usr/bin/env bash
avail="${DF_AVAIL:-100000000000}"
for arg; do
    if [[ "$arg" == --target || "$arg" == --target=* ]]; then
        printf "df: unrecognized option '--target'\n" >&2
        exit 1
    fi
done
printf 'Filesystem         1-blocks        Used   Available Capacity Mounted on\n'
printf '/dev/sdb1      125425008640 45071474688 %14s      38%% %s\n' "$avail" "${DF_MOUNT:-/stub}"
EOF
    cat >"$W/bin/mountpoint" <<'EOF'
#!/usr/bin/env bash
exit "${MOUNTPOINT_STATUS:-1}"
EOF
    cat >"$W/bin/pgrep" <<'EOF'
#!/usr/bin/env bash
exit "${PGREP_STATUS:-1}"
EOF
    cat >"$W/bin/flock" <<'EOF'
#!/usr/bin/env bash
exit "${FLOCK_STATUS:-0}"
EOF
    cat >"$W/bin/curl" <<'EOF'
#!/usr/bin/env bash
printf 'network access attempted\n' >&2
exit 99
EOF
    cat >"$W/bin/rpm" <<'EOF'
#!/usr/bin/env bash
printf 'rpm %s\n' "$*" >>"$CALLS"
while (($#)); do
    case "$1" in
        -q)
            shift
            if [[ "${1:-}" == --whatprovides ]]; then
                shift
                exit "${WHATPROVIDES_STATUS:-1}"
            fi
            exit "${RPM_Q_STATUS:-1}"
            ;;
        --whatprovides)
            shift
            exit "${WHATPROVIDES_STATUS:-1}"
            ;;
        --import)
            exit 0
            ;;
        -qlp)
            shift
            printf '/usr/include/linux/limits.h\n/usr/include/asm/types.h\n'
            exit 0
            ;;
    esac
    shift
done
exit 0
EOF
    cat >"$W/bin/rpmkeys" <<'EOF'
#!/usr/bin/env bash
for arg; do
    [[ "$arg" == --import ]] && exit 0
done
printf 'rpmkeys %s\n' "$*" >>"$CALLS"
if [[ "${RPMKEYS_VERDICT:-OK}" == OK ]]; then
    printf 'package.rpm: digests SIGNATURES OK\n'
else
    printf 'package.rpm: digests SIGNATURES NOT OK\n'
    printf 'Key ID 0000000000000000: NOKEY\n'
fi
EOF
    cat >"$W/bin/chroot" <<'EOF'
#!/usr/bin/env bash
printf 'chroot %s\n' "$*" >>"$CALLS"
shift
while (($#)); do
    case "$1" in
        /usr/bin/env) shift; while (($#)); do
            case "$1" in
                *=*) shift ;;
                -i|--ignore-environment) shift ;;
                *) break ;;
            esac
        done ;;
        *) break ;;
    esac
done
exec "$@"
EOF
    cat >"$W/bin/dnf5" <<'EOF'
#!/usr/bin/env bash
printf 'dnf5 %s\n' "$*" >>"$CALLS"
exit 0
EOF
    cat >"$W/bin/sudo" <<'EOF'
#!/usr/bin/env bash
[[ "$1" == -n ]] && shift
exec "$@"
EOF
    cat >"$W/bin/rsync" <<'EOF'
#!/usr/bin/env bash
dry=0 src="" dst=""
args=()
for arg; do
    case "$arg" in
        -n) dry=1 ;;
        -aHAX|--numeric-ids|--checksum|--itemize-changes|--) ;;
        *) args+=("$arg") ;;
    esac
done
((dry)) && exit 0
src="${args[0]%/}"
dst="${args[1]%/}"
mkdir -p -- "$dst"
cp -a -- "$src"/. "$dst"/
EOF
    cat >"$W/bin/install" <<'EOF'
#!/usr/bin/env bash
args=()
mode=""
while (($#)); do
    case "$1" in
        -d) mkdir -p -- "${!#}"; exit 0 ;;
        -m) mode="$2"; shift 2 ;;
        --) shift ;;
        *) args+=("$1"); shift ;;
    esac
done
cp -a -- "${args[0]}" "${args[1]}"
[[ -n "$mode" ]] && chmod "$mode" "${args[1]}"
exit 0
EOF
    cat >"$W/private/checkout/mql" <<'EOF'
#!/usr/bin/env bash
set -eu
case "$1" in
    config)
        if [[ "${MQL_CONFIG_BAD:-0}" == 1 ]]; then
            printf 'MQL_ROOTFS=/mnt/maquilinux\n'
        else
            printf 'MQL_ROOTFS=%s\nMQL_SNAPSHOT_DIR=%s\nMQL_REPO_DEST=%s\n' \
                "$MQL_ROOTFS" "$MQL_SNAPSHOT_DIR" "$MQL_REPO_DEST"
        fi
        ;;
    backup) printf 'snapshot %s\n' "$*" >>"$CALLS" ;;
    build) printf 'build %s\n' "$2" >>"$CALLS" ;;
    lint) exit 0 ;;
    *) exit 99 ;;
esac
EOF
    chmod +x "$W/bin/"* "$W/private/checkout/mql"
    export PATH="$W/bin:$PATH"
}

run_script() {
    run "$SCRIPT" "$@"
}

@test "no phase prints usage and exits 2" {
    run_script
    [ "$status" -eq 2 ]
    [[ "$output" == *"Usage: thinkcentre-dev-bootstrap.sh --phase"* ]]
}

@test "unknown phase exits 2" {
    run_script --phase nope
    [ "$status" -eq 2 ]
    [[ "$output" == *"unknown phase: nope"* ]]
}

@test "preflight default is dry-run and writes nothing" {
    run_script --phase preflight
    [ "$status" -eq 0 ]
    [[ "$output" == *"dry-run"* ]]
    [ ! -e "$MQL_WORK_DIR" ]
}

@test "preflight refuses a non-thinkcentre host" {
    export HOSTNAME_STUB=rog
    run_script --phase preflight
    [ "$status" -ne 0 ]
    [[ "$output" == *"thinkcentre"* ]]
}

@test "preflight refuses a missing session root" {
    export MQL_SESSION_ROOT="$W/absent"
    export MQL_LOCK_FILE="$W/absent/chain.lock"
    run_script --phase preflight
    [ "$status" -ne 0 ]
    [[ "$output" == *"session root missing"* ]]
}

@test "preflight refuses a missing chain.lock instead of recreating it" {
    rm -f "$MQL_LOCK_FILE"
    run_script --phase preflight
    [ "$status" -ne 0 ]
    [[ "$output" == *"refusing to recreate"* ]]
    [ ! -e "$MQL_LOCK_FILE" ]
}

@test "preflight refuses a non-ext4 external filesystem" {
    export FSTYPE_STUB=xfs
    run_script --phase preflight
    [ "$status" -ne 0 ]
    [[ "$output" == *"expected ext4"* ]]
}

@test "preflight refuses a read-only external mount" {
    cat >"$W/bin/findmnt" <<'EOF'
#!/usr/bin/env bash
[[ "$1" == -R ]] && exit 1
field="" target=""
while (($#)); do
    case "$1" in
        -o) field="$2"; shift 2 ;;
        --target) target="$2"; shift 2 ;;
        *) shift ;;
    esac
done
case "$field" in
    FSTYPE) printf 'ext4\n' ;;
    TARGET) [[ "$target" == "$MQL_EXT_MNT" ]] && printf '%s\n' "$MQL_EXT_MNT" || printf '/\n' ;;
    OPTIONS) printf 'ro,relatime\n' ;;
esac
EOF
    chmod +x "$W/bin/findmnt"
    run_script --phase preflight
    [ "$status" -ne 0 ]
    [[ "$output" == *"not mounted read-write"* ]]
}

@test "reads free space with a POSIX df that has no --target option" {
    run_script --phase preflight
    [ "$status" -eq 0 ]
    [[ "$output" == *"external free space 93.1 GiB"* ]]
    [[ "$output" != *"cannot read free space"* ]]
}

@test "parses the header line of df --output=avail without treating it as a number" {
    run_script --phase preflight
    [ "$status" -eq 0 ]
    [[ "$output" != *"integer expression"* ]]
    [[ "$output" != *"below 40 GiB"* ]]
}

@test "falls back to stat -f when df reports no numeric field" {
    cat >"$W/bin/df" <<'EOF'
#!/usr/bin/env bash
printf 'garbage output\n'
exit 0
EOF
    chmod +x "$W/bin/df"
    cat >"$W/bin/stat" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$CALLS"
printf '18050548 4096\n'
EOF
    chmod +x "$W/bin/stat"
    run_script --phase preflight
    [ "$status" -eq 0 ]
    [[ "$output" == *"external free space 68.9 GiB"* ]]
    grep -q -- '-f -c' "$CALLS"
}

@test "preflight refuses less than 40 GiB free" {
    export DF_AVAIL=1000
    run_script --phase preflight
    [ "$status" -ne 0 ]
    [[ "$output" == *"below 40 GiB"* ]]
}

@test "preflight refuses a held chain.lock" {
    export FLOCK_STATUS=1
    run_script --phase preflight
    [ "$status" -ne 0 ]
    [[ "$output" == *"chain.lock is held"* ]]
}

@test "preflight refuses a running builder process" {
    export PGREP_STATUS=0
    run_script --phase preflight
    [ "$status" -ne 0 ]
    [[ "$output" == *"process 'mql' is running"* ]]
}

@test "preflight refuses when a target path is a mountpoint" {
    export MOUNTPOINT_STATUS=0
    run_script --phase preflight
    [ "$status" -ne 0 ]
    [[ "$output" == *"target path is a mountpoint"* ]]
}

@test "verify-seed fails closed on a digest mismatch" {
    mkdir -p "$MQL_SEED_DIR/var/lib/rpm"
    printf 'pkg\n' >"$MQL_SEED_DIR/package-list.txt"
    printf 'db\n' >"$MQL_SEED_DIR/var/lib/rpm/rpmdb.sqlite"
    export MQL_PIN_PKG_LIST_SHA=0000000000000000000000000000000000000000000000000000000000000000
    export MQL_PIN_RPMDB_SHA=0000000000000000000000000000000000000000000000000000000000000000
    run_script --phase verify-seed
    [ "$status" -ne 0 ]
    [[ "$output" == *"package-list digest mismatch"* ]]
}

@test "verify-seed passes on the pinned digests" {
    mkdir -p "$MQL_SEED_DIR/var/lib/rpm"
    printf 'pkg\n' >"$MQL_SEED_DIR/package-list.txt"
    printf 'db\n' >"$MQL_SEED_DIR/var/lib/rpm/rpmdb.sqlite"
    export MQL_PIN_PKG_LIST_SHA="$(sha256sum "$MQL_SEED_DIR/package-list.txt" | cut -d' ' -f1)"
    export MQL_PIN_RPMDB_SHA="$(sha256sum "$MQL_SEED_DIR/var/lib/rpm/rpmdb.sqlite" | cut -d' ' -f1)"
    run_script --phase verify-seed
    [ "$status" -eq 0 ]
    [[ "$output" == *"seed verified"* ]]
}

@test "file_count and du_bytes run elevated so root-owned trees are counted fully" {
    mkdir -p "$MQL_PRIVATE_DIR/rootfs/base.staging/sub"
    printf 'x\n' >"$MQL_PRIVATE_DIR/rootfs/base.staging/sub/file"
    cat >"$W/bin/find" <<'EOF'
#!/usr/bin/env bash
printf 'find %s\n' "$*" >>"$CALLS"
exec /run/current-system/sw/bin/find "$@"
EOF
    chmod +x "$W/bin/find"
    run_script --phase archive-copy --apply
    [ "$status" -eq 0 ]
    grep -q 'find .* -xdev -printf x' "$CALLS"
}

@test "du_bytes ignores a non-numeric du result instead of trusting it" {
    mkdir -p "$MQL_PRIVATE_DIR/rootfs/base.staging"
    printf 'x\n' >"$MQL_PRIVATE_DIR/rootfs/base.staging/file"
    cat >"$W/bin/du" <<'EOF'
#!/usr/bin/env bash
printf 'du failed\n'
exit 1
EOF
    chmod +x "$W/bin/du"
    run_script --phase archive-copy
    [ "$status" -ne 0 ]
    [[ "$output" == *"cannot measure candidate size"* ]]
}

@test "archive-copy plans the smallest candidate first" {
    mkdir -p "$MQL_PRIVATE_DIR/rootfs/base.unverified-2" "$MQL_PRIVATE_DIR/rootfs/base.failed-rsync-1"
    dd if=/dev/zero of="$MQL_PRIVATE_DIR/rootfs/base.unverified-2/big" bs=4096 count=8 status=none
    printf 'x\n' >"$MQL_PRIVATE_DIR/rootfs/base.failed-rsync-1/small"
    run_script --phase archive-copy
    [ "$status" -eq 0 ]
    local small big
    small="$(printf '%s\n' "$output" | grep -n 'copy base.failed-rsync-1' | cut -d: -f1)"
    big="$(printf '%s\n' "$output" | grep -n 'copy base.unverified-2' | cut -d: -f1)"
    [ -n "$small" ] && [ -n "$big" ] && [ "$small" -lt "$big" ]
}

@test "archive-copy copies while keeping 10 GiB headroom free" {
    mkdir -p "$MQL_PRIVATE_DIR/rootfs/base.unverified-2" "$MQL_PRIVATE_DIR/rootfs/base.staging"
    dd if=/dev/zero of="$MQL_PRIVATE_DIR/rootfs/base.unverified-2/a" bs=1M count=8 status=none
    dd if=/dev/zero of="$MQL_PRIVATE_DIR/rootfs/base.staging/b" bs=1M count=8 status=none
    export DF_AVAIL=$((11 * 1024 * 1024 * 1024))
    run_script --phase archive-copy
    [ "$status" -eq 0 ]
    [[ "$output" == *"reserving 10.0 GiB headroom"* ]]
    [ "$(printf '%s\n' "$output" | grep -c 'DRY-RUN: sudo -n rsync')" -eq 2 ]
}

@test "archive-copy skips a candidate that would break the headroom floor" {
    mkdir -p "$MQL_PRIVATE_DIR/rootfs/base.unverified-2" "$MQL_PRIVATE_DIR/rootfs/base.staging"
    dd if=/dev/zero of="$MQL_PRIVATE_DIR/rootfs/base.unverified-2/big" bs=1M count=64 status=none
    printf 'x\n' >"$MQL_PRIVATE_DIR/rootfs/base.staging/small"
    export DF_AVAIL=$((10 * 1024 * 1024 * 1024 + 2 * 1024 * 1024))
    run_script --phase archive-copy
    [ "$status" -eq 0 ]
    [[ "$output" == *"skipping base.unverified-2"* ]]
    [[ "$output" == *"left in place for lack of space"* ]]
    [ "$(printf '%s\n' "$output" | grep -c 'DRY-RUN: sudo -n rsync')" -eq 1 ]
}

@test "archive-copy apply copies, verifies, writes a manifest and keeps originals" {
    mkdir -p "$MQL_PRIVATE_DIR/rootfs/base.staging/sub"
    printf 'payload\n' >"$MQL_PRIVATE_DIR/rootfs/base.staging/sub/file"
    run_script --phase archive-copy --apply
    [ "$status" -eq 0 ]
    [ -f "$MQL_WORK_DIR/archive/base.staging/sub/file" ]
    [ -f "$MQL_WORK_DIR/archive/base.staging.manifest.txt" ]
    [ -f "$MQL_PRIVATE_DIR/rootfs/base.staging/sub/file" ]
    [[ "$output" == *"originals were NOT deleted"* ]]
}

@test "configure rewrites mql.local to the private layout and keeps a backup" {
    printf 'MQL_ROOTFS=/mnt/maquilinux\nMQL_SNAPSHOT_DIR=/mnt/maquilinux/snapshots\n' \
        >"$MQL_CHECKOUT/mql.local"
    run_script --phase configure --apply
    [ "$status" -eq 0 ]
    grep -qx "MQL_ROOTFS=$MQL_PRIVATE_ROOTFS" "$MQL_CHECKOUT/mql.local"
    grep -qx "MQL_SNAPSHOT_DIR=$MQL_PRIVATE_SNAPSHOTS" "$MQL_CHECKOUT/mql.local"
    grep -qx "MQL_REPO_DEST=$MQL_PRIVATE_REPO_DEST" "$MQL_CHECKOUT/mql.local"
    ! grep -q '/mnt/maquilinux' "$MQL_CHECKOUT/mql.local"
    compgen -G "$MQL_CHECKOUT/mql.local.bak-*" >/dev/null
    [ -d "$MQL_PRIVATE_ROOTFS/layers/upper" ]
    [ -d "$MQL_PRIVATE_ROOTFS/merged" ]
}

@test "configure fails when mql config still reports a live path" {
    printf 'MQL_ROOTFS=/mnt/maquilinux\n' >"$MQL_CHECKOUT/mql.local"
    export MQL_CONFIG_BAD=1
    run_script --phase configure --apply
    [ "$status" -ne 0 ]
    [[ "$output" == *"still reports a live or NVMe path"* ]]
}

@test "configure dry-run does not touch mql.local" {
    printf 'MQL_ROOTFS=/mnt/maquilinux\n' >"$MQL_CHECKOUT/mql.local"
    run_script --phase configure
    [ "$status" -eq 0 ]
    grep -qx 'MQL_ROOTFS=/mnt/maquilinux' "$MQL_CHECKOUT/mql.local"
    compgen -G "$MQL_CHECKOUT/mql.local.bak-*" >/dev/null && return 1
    return 0
}

@test "build-headers dry-run performs no network access" {
    run_script --phase build-headers
    [ "$status" -eq 0 ]
    [[ "$output" == *"dry-run"* ]]
    [[ "$output" == *"flock -n 9"* ]]
    [[ "$output" != *"network access attempted"* ]]
}

@test "install-signed requires an explicit rpm directory" {
    run_script --phase install-signed --apply
    [ "$status" -ne 0 ]
    [[ "$output" == *"needs --rpm-dir"* ]]
}

@test "install-signed refuses an RPM without a trusted key" {
    mkdir -p "$W/signed" "$MQL_PRIVATE_ROOTFS/base"
    : >"$W/signed/linux-api-headers-6.rpm"
    export RPMKEYS_VERDICT=NOKEY
    run_script --phase install-signed --apply --rpm-dir "$W/signed"
    echo "RC=$status"; echo "$output" | tail -8
    [ "$status" -ne 0 ]
    [[ "$output" == *"signature verification failed"* ]]
    ! grep -q 'dnf5' "$CALLS"
}

@test "install-signed installs only verified RPMs with signature checks on" {
    mkdir -p "$W/signed" "$MQL_PRIVATE_ROOTFS/base" "$MQL_CHECKOUT"
    : >"$W/signed/linux-api-headers-6.rpm"
    cat >"$MQL_CHECKOUT/mql" <<'EOF'
#!/usr/bin/env bash
printf 'mql %s\n' "$*" >>"$CALLS"
exit 0
EOF
    chmod +x "$MQL_CHECKOUT/mql"
    printf '#!/usr/bin/env bash\nexit 0\n' >"$W/bin/mountpoint"
    chmod +x "$W/bin/mountpoint"
    run_script --phase install-signed --apply --rpm-dir "$W/signed"
    [ "$status" -eq 0 ]
    grep -q 'gpgcheck=1' "$CALLS"
    grep -q 'localpkg_gpgcheck=1' "$CALLS"
    grep -q 'snapshot create-upper pre-install-signed' "$CALLS"
    grep -q 'snapshot create-upper post-install-signed' "$CALLS"
}

@test "install-signed leaves the base untouched when verification fails" {
    mkdir -p "$W/signed" "$MQL_PRIVATE_ROOTFS/base"
    : >"$W/signed/linux-api-headers-6.rpm"
    export RPMKEYS_VERDICT=NOTOK
    run_script --phase install-signed --apply --rpm-dir "$W/signed"
    [ "$status" -ne 0 ]
    ! grep -q 'dnf5' "$CALLS"
}

@test "sync_headers_spec no-ops when spec and destination are the same file" {
    export MQL_CHECKOUT="$W"
    mkdir -p "$W/SPECS"
    printf 'Name: linux-api-headers\n' >"$W/SPECS/linux-api-headers.spec"
    cat >"$W/bin/install" <<'EOF'
#!/usr/bin/env bash
printf 'install %s\n' "$*" >>"$CALLS"
exit 0
EOF
    chmod +x "$W/bin/install"
    run_script --phase build-headers
    [[ "$output" == *"already in place (same file)"* ]]
    ! grep -q '^install ' "$CALLS"
}

@test "build-headers mounts the chroot instead of taking its own snapshots" {
    export MQL_CHECKOUT="$W"
    mkdir -p "$W"/{RPMS/x86_64,SPECS,SOURCES}
    printf 'Name: linux-api-headers\n' >"$W/SPECS/linux-api-headers.spec"
    cat >"$W/bin/unshare" <<'EOF'
#!/usr/bin/env bash
while (($#)); do
    case "$1" in
        -m|--propagation) shift; [[ "$1" == private ]] && shift ;;
        --) shift; break ;;
        *) break ;;
    esac
done
exec "$@"
EOF
    chmod +x "$W/bin/unshare"
    cat >"$W/mql" <<'EOF'
#!/usr/bin/env bash
printf 'mql %s\n' "$*" >>"$CALLS"
if [[ "$1" == chroot && "$2" == --mount ]]; then
    mkdir -p "$MQL_PRIVATE_ROOTFS/merged"
    : >"$MOUNT_FLAG"
fi
if [[ "$1" == build ]]; then
    mkdir -p "$MQL_CHECKOUT/RPMS/x86_64"
    printf 'rpm\n' >"$MQL_CHECKOUT/RPMS/x86_64/linux-api-headers-6.17.9-1.m264.x86_64.rpm"
fi
exit 0
EOF
    cat >"$W/bin/mountpoint" <<'EOF'
#!/usr/bin/env bash
[[ -f "${MOUNT_FLAG:-/nonexistent}" ]]
EOF
    chmod +x "$W/mql"
    printf 'stub-tarball\n' >"$W/SOURCES/linux-6.17.9.tar.xz"
    export MOUNT_FLAG="$W/mounted.flag"
    export MQL_KERNEL_SHA256="$(sha256sum "$W/SOURCES/linux-6.17.9.tar.xz" | cut -d" " -f1)"
    run_script --phase build-headers --apply
    grep -q 'mql chroot --mount' "$CALLS"
    grep -q 'mql build linux-api-headers' "$CALLS"
    ! grep -q 'backup snapshot' "$CALLS"
}

@test "payload verification falls back to the chroot when the host has no rpm" {
    export MQL_CHECKOUT="$W"
    mkdir -p "$W"/{RPMS/x86_64,SPECS,SOURCES}
    printf 'Name: linux-api-headers\n' >"$W/SPECS/linux-api-headers.spec"
    printf 'stub\n' >"$W/SOURCES/linux-6.17.9.tar.xz"
    export MQL_KERNEL_SHA256="$(sha256sum "$W/SOURCES/linux-6.17.9.tar.xz" | cut -d" " -f1)"
    cat >"$W/mql" <<'EOF'
#!/usr/bin/env bash
printf 'mql %s\n' "$*" >>"$CALLS"
exit 0
EOF
    chmod +x "$W/mql"
    cat >"$W/bin/unshare" <<'EOF'
#!/usr/bin/env bash
while (($#)); do
    case "$1" in
        -m|--propagation) shift; [[ "$1" == private ]] && shift ;;
        --) shift; break ;;
        *) break ;;
    esac
done
exec "$@"
EOF
    chmod +x "$W/bin/unshare"
    cat >"$W/bin/chroot" <<'EOF'
#!/usr/bin/env bash
printf 'chroot %s\n' "$*" >>"$CALLS"
printf '/usr/include/linux/limits.h\n'
exit 0
EOF
    chmod +x "$W/bin/chroot"
    printf '#!/usr/bin/env bash\nexit 0\n' >"$W/bin/mountpoint"
    chmod +x "$W/bin/mountpoint"
    cat >"$W/bin/rpm" <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
    chmod +x "$W/bin/rpm"
    printf 'rpm\n' >"$W/RPMS/x86_64/linux-api-headers-6.17.9-1.m264.x86_64.rpm"
    run_script --phase build-headers --apply
    grep -q 'chroot .*rpm -qlp /workspace/RPMS/x86_64/linux-api-headers' "$CALLS"
    [[ "$output" == *"RPM payload restricted to usr/include"* ]]
}

@test "bootstrap-chain picks the next package whose BuildRequires are satisfied" {
    run_script --phase bootstrap-chain --next
    [ "$status" -eq 0 ]
    [[ "$output" == *"blocked alpha"* ]]
    [[ "$output" == *"next: beta"* ]]
    [[ "$output" == *"--internal-build-spec beta"* ]]
}

@test "all-safe runs the safe phases in order" {
    mkdir -p "$MQL_SEED_DIR/var/lib/rpm"
    printf 'pkg\n' >"$MQL_SEED_DIR/package-list.txt"
    printf 'db\n' >"$MQL_SEED_DIR/var/lib/rpm/rpmdb.sqlite"
    export MQL_PIN_PKG_LIST_SHA="$(sha256sum "$MQL_SEED_DIR/package-list.txt" | cut -d' ' -f1)"
    export MQL_PIN_RPMDB_SHA="$(sha256sum "$MQL_SEED_DIR/var/lib/rpm/rpmdb.sqlite" | cut -d' ' -f1)"
    printf 'MQL_ROOTFS=/mnt/maquilinux\n' >"$MQL_CHECKOUT/mql.local"
    run_script --phase all-safe
    [ "$status" -eq 0 ]
    local order
    order="$(printf '%s\n' "$output" | grep -o 'phase [a-z-]*' | awk '{print $2}' | paste -sd, -)"
    [ "$order" = "preflight,layout,verify-seed,archive-copy,configure" ]
}

@test "layout creates the private directories without deleting existing data" {
    mkdir -p "$MQL_WORK_DIR/logs"
    printf 'keep\n' >"$MQL_WORK_DIR/logs/keep.txt"
    run_script --phase layout --apply
    [ "$status" -eq 0 ]
    for dir in rootfs snapshots repo staging logs rpms-out; do
        [ -d "$MQL_WORK_DIR/$dir" ]
    done
    [ -f "$MQL_WORK_DIR/logs/keep.txt" ]
}

@test "archive-copy refuses a candidate that is a mountpoint" {
    mkdir -p "$MQL_PRIVATE_DIR/rootfs/base.staging"
    printf 'x\n' >"$MQL_PRIVATE_DIR/rootfs/base.staging/file"
    export MOUNTPOINT_STATUS=0
    run_script --phase archive-copy --apply
    [ "$status" -ne 0 ]
    [[ "$output" == *"candidate is a mountpoint"* ]]
}

@test "status marks a built but unsigned package" {
    mkdir -p "$MQL_CHECKOUT/RPMS/x86_64"
    : >"$MQL_CHECKOUT/RPMS/x86_64/beta-1-1.x86_64.rpm"
    run_script --phase status
    [ "$status" -eq 0 ]
    [[ "$output" == *"built-unsigned"* ]]
}

@test "status reports an ordered plan and a next action" {
    run_script --phase status
    [ "$status" -eq 0 ]
    [[ "$output" == *"bootstrap progress"* ]]
    [[ "$output" == *"next action:"* ]]
    [[ "$output" == *"alpha"* ]]
}

@test "status warns when external free space is below the build floor" {
    export DF_AVAIL=1000000000
    run_script --phase status
    [ "$status" -eq 0 ]
    [[ "$output" == *"below the build floor"* ]]
    [[ "$output" == *"free external space to at least 8 GiB"* ]]
}

@test "status accepts free space at the build floor" {
    export DF_AVAIL=9000000000
    run_script --phase status
    [ "$status" -eq 0 ]
    [[ "$output" == *"meets the 8 GiB build floor"* ]]
}

@test "snapshot prune keeps the newest two complete pairs and removes older ones" {
    local snap="$MQL_PRIVATE_SNAPSHOTS" tag
    mkdir -p "$MQL_WORK_DIR"
    for tag in 20260101-000000-000000001-pre-a 20260101-000001-000000002-post-a \
               20260102-000000-000000003-pre-b 20260102-000001-000000004-post-b \
               20260103-000000-000000005-pre-c 20260103-000001-000000006-post-c; do
        mkdir -p "$snap/$tag/upper"
        printf '{}\n' >"$snap/$tag/manifest.jsonl"
    done
    run bash -c '
        source "'"$SCRIPT"'"
        DRY_RUN=0
        LOG_DIR="'"$MQL_BOOTSTRAP_LOG_DIR"'"
        TIMESTAMP=test
        prune_snapshots
    '
    [ "$status" -eq 0 ]
    [ ! -e "$snap/20260101-000000-000000001-pre-a" ]
    [ ! -e "$snap/20260101-000001-000000002-post-a" ]
    [ -d "$snap/20260102-000000-000000003-pre-b" ]
    [ -d "$snap/20260102-000001-000000004-post-b" ]
    [ -d "$snap/20260103-000000-000000005-pre-c" ]
    [ -d "$snap/20260103-000001-000000006-post-c" ]
}

@test "snapshot prune never removes the seed or anything outside snapshots" {
    local snap="$MQL_PRIVATE_SNAPSHOTS"
    mkdir -p "$MQL_WORK_DIR/rootfs/base" "$snap"
    printf 'seed\n' >"$MQL_WORK_DIR/rootfs/base/sentinel"
    printf 'keep\n' >"$MQL_WORK_DIR/keep.txt"
    run bash -c '
        source "'"$SCRIPT"'"
        DRY_RUN=0
        LOG_DIR="'"$MQL_BOOTSTRAP_LOG_DIR"'"
        TIMESTAMP=test
        prune_snapshots
    '
    [ "$status" -eq 0 ]
    [ -f "$MQL_WORK_DIR/rootfs/base/sentinel" ]
    [ -f "$MQL_WORK_DIR/keep.txt" ]
}

@test "snapshot prune prints a stale partial but removes nothing in dry-run" {
    local snap="$MQL_PRIVATE_SNAPSHOTS"
    mkdir -p "$snap/20260104-000000-000000007-mount-x.partial/base"
    run bash -c '
        source "'"$SCRIPT"'"
        DRY_RUN=1
        LOG_DIR="'"$MQL_BOOTSTRAP_LOG_DIR"'"
        TIMESTAMP=test
        prune_snapshots
    '
    [ "$status" -eq 0 ]
    [[ "$output" == *"would remove partial snapshot 20260104-000000-000000007-mount-x.partial"* ]]
    [ -d "$snap/20260104-000000-000000007-mount-x.partial" ]
}

@test "mount phase refuses to report success when the overlay is not a mountpoint" {
    mkdir -p "$MQL_PRIVATE_ROOTFS/merged"
    export MOUNTPOINT_STATUS=1
    run bash -c '
        source "'"$SCRIPT"'"
        DRY_RUN=0
        mql_run() { return 0; }
        die() { printf "[ERROR] %s\n" "$*" >&2; exit 1; }
        ensure_build_chroot_mounted
    '
    [ "$status" -ne 0 ]
    [[ "$output" == *"not a mountpoint"* ]]
}

@test "mount phase refreshes bind mounts when the overlay is already mounted" {
    mkdir -p "$MQL_PRIVATE_ROOTFS/merged/workspace"
    export MOUNTPOINT_STATUS=0
    run bash -c '
        source "'"$SCRIPT"'"
        DRY_RUN=0
        mql_run() { printf "mql-called\n"; return 0; }
        ensure_build_chroot_mounted
    '
    [ "$status" -eq 0 ]
    [[ "$output" == *"refreshing the bind mounts"* ]]
    [[ "$output" == *"mql-called"* ]]
}

@test "mount phase fails when the workspace bind mount is missing" {
    mkdir -p "$MQL_PRIVATE_ROOTFS/merged"
    export MOUNTPOINT_STATUS=0
    export WORKSPACE_MOUNT_STATUS=1
    run bash -c '
        source "'"$SCRIPT"'"
        DRY_RUN=0
        mql_run() { return 0; }
        mountpoint() { [[ "${!#}" == */workspace ]] && return "${WORKSPACE_MOUNT_STATUS:-1}"; return 0; }
        die() { printf "[ERROR] %s\n" "$*" >&2; exit 1; }
        ensure_build_chroot_mounted
    '
    [ "$status" -ne 0 ]
    [[ "$output" == *"is not a bind mount"* ]]
}

@test "spec_package_names lists the main package and its subpackages" {
    printf 'Name:           alpha\n%%package devel\n\n%%description\nx\n' >"$W/SPECS/alpha.spec"
    run bash -c '
        source "'"$SCRIPT"'"
        spec_package_names alpha
    '
    [ "$status" -eq 0 ]
    [ "$output" = "$(printf 'alpha\nalpha-devel')" ]
}

@test "built_rpms hands off every subpackage of a spec" {
    local d="$MQL_CHECKOUT/RPMS/x86_64"
    mkdir -p "$d"
    printf 'Name:           alpha\n%%package devel\n' >"$W/SPECS/alpha.spec"
    printf 'x\n' >"$d/alpha-1-1.x86_64.rpm"
    printf 'x\n' >"$d/alpha-devel-1-1.x86_64.rpm"
    printf 'x\n' >"$d/alpha-doc-2-1.noarch.rpm"
    printf 'x\n' >"$d/beta-1-1.x86_64.rpm"
    run bash -c '
        source "'"$SCRIPT"'"
        built_rpms alpha
    '
    [ "$status" -eq 0 ]
    [[ "$output" == *"alpha-1-1.x86_64.rpm"* ]]
    [[ "$output" == *"alpha-devel-1-1.x86_64.rpm"* ]]
    [[ "$output" != *"alpha-doc-2-1.noarch.rpm"* ]]
    [[ "$output" != *"beta-1-1.x86_64.rpm"* ]]
}

@test "status resolves specs from the package layout" {
    mkdir -p "$W/packages/alpha"
    mv "$W/SPECS/alpha.spec" "$W/packages/alpha/alpha.spec"
    run_script --phase status
    [ "$status" -eq 0 ]
    [[ "$output" == *"bootstrap progress"* ]]
    [[ "$output" != *"no-spec"* ]]
}

@test "headers reuse a verified kernel cache in the package source directory" {
    mkdir -p "$W/packages/linux/sources" "$MQL_CHECKOUT/packages/linux-api-headers"
    local cached="$W/packages/linux/sources/linux-6.17.9.tar.xz"
    printf 'stub archive\n' >"$cached"
    export MQL_KERNEL_SHA256="$(sha256sum "$cached" | cut -d' ' -f1)"
    run bash -c 'source "$1"; DRY_RUN=0; kernel_source_apply' bash "$SCRIPT"
    [ "$status" -eq 0 ]
    cmp "$cached" "$MQL_CHECKOUT/packages/linux-api-headers/sources/${cached##*/}"
}

@test "chroot import uses the exact external certificate" {
    printf 'external pin\n' >"$MQL_CERT_FILE"
    cat >"$W/bin/cat_stub" <<'EOF'
#!/usr/bin/env bash
[[ "$1" == --import ]] || exit 1
cat "$2"
EOF
    chmod +x "$W/bin/cat_stub"
    run bash -c '
        source "$1"
        chroot_run() { "$@"; }
        import_chroot_certificate cat_stub
    ' bash "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$output" = "external pin" ]
}
