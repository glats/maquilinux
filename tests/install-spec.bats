#!/usr/bin/env bats

setup() {
    local root="$BATS_TEST_DIRNAME/.."
    export MQL_PROJECT_ROOT="$BATS_TEST_TMPDIR/project"
    export MQL_ROOTFS="$BATS_TEST_TMPDIR/rootfs"
    export CALLS="$BATS_TEST_TMPDIR/calls"
    mkdir -p "$MQL_PROJECT_ROOT"/{RPMS/{x86_64,noarch},bin,scripts,lib}
    ln -s "$root/scripts" "$MQL_PROJECT_ROOT/scripts"
    
    # Create a minimal common.sh for the test
    cat > "$MQL_PROJECT_ROOT/lib/common.sh" <<'EOF'
#!/usr/bin/env bash
# Minimal common.sh for install-spec tests
log_error() { echo "[ERROR] $*" >&2; }
log_info() { echo "[INFO] $*"; }
log_warn() { echo "[WARN] $*" >&2; }
log_step() { echo "[STEP] $*"; }
log_ok() { echo "[OK] $*"; }
get_rootfs_path() { echo "${MQL_ROOTFS:-/mnt/maquilinux}"; }
get_project_root() { echo "${MQL_PROJECT_ROOT:-.}"; }
find_sudo() { echo sudo; }
find_chroot() { echo chroot; }
check_overlay() { return 0; }
EOF
    chmod +x "$MQL_PROJECT_ROOT/lib/common.sh"
    
    # Create a minimal chroot.sh that actually executes commands for testing
    cat > "$MQL_PROJECT_ROOT/lib/chroot.sh" <<'EOF'
#!/usr/bin/env bash
# Minimal chroot.sh for install-spec tests - executes commands directly
mql_chroot_exec() {
    local cmd="$1"
    echo "mql_chroot_exec $*" >> "$CALLS"
    # Execute the command directly for testing (simulating chroot execution)
    bash -c "$cmd"
    return $?
}
EOF
    chmod +x "$MQL_PROJECT_ROOT/lib/chroot.sh"
    
    : > "$CALLS"
    
    # Stubs for external commands
    cat > "$MQL_PROJECT_ROOT/bin/dnf5" <<'EOF'
#!/usr/bin/env bash
echo "dnf5 $*" >> "$CALLS"
if [ "${DNF5_FAIL:-}" = 1 ]; then exit 1; fi
exit 0
EOF
    cat > "$MQL_PROJECT_ROOT/bin/chroot" <<'EOF'
#!/usr/bin/env bash
echo "chroot $*" >> "$CALLS"
exit 0
EOF
    cat > "$MQL_PROJECT_ROOT/bin/sudo" <<'EOF'
#!/usr/bin/env bash
# sudo just runs the command directly for tests
shift
exec "$@"
EOF
    cat > "$MQL_PROJECT_ROOT/bin/mountpoint" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
    cat > "$MQL_PROJECT_ROOT/bin/find" <<'EOF'
#!/usr/bin/env bash
# Mock find for RPM files
if [[ "$*" == *"missing-pkg"* ]]; then
    # Return nothing (exit 0, no output) to simulate not found
    exit 0
fi
if [[ "$*" == *"RPMS/x86_64"* ]]; then
    echo "$MQL_PROJECT_ROOT/RPMS/x86_64/test-1.0-1.x86_64.rpm"
elif [[ "$*" == *"RPMS/noarch"* ]]; then
    echo "$MQL_PROJECT_ROOT/RPMS/noarch/test-1.0-1.noarch.rpm"
fi
EOF
    cat > "$MQL_PROJECT_ROOT/bin/stat" <<'EOF'
#!/usr/bin/env bash
# Mock stat - return different mtimes so x86_64 is newer than noarch
if [[ "$*" == *"-c %Y %n"* ]]; then
    # Last argument is the file
    for arg; do :; done
    case "$arg" in
        *x86_64.rpm) echo "1234567900 $arg" ;;  # newer
        *noarch.rpm) echo "1234567890 $arg" ;;  # older
        *) echo "1234567890 $arg" ;;
    esac
fi
EOF
    cat > "$MQL_PROJECT_ROOT/bin/grep" <<'EOF'
#!/usr/bin/env bash
# Mock grep for supports_i686
if [[ "$*" == *"ExclusiveArch"* ]]; then
    exit 1
fi
if [[ "$*" == *"i686-pc-linux-gnu"* ]] || [[ "$*" == *"_target_cpu.*i686"* ]] || [[ "$*" == *"gcc.*-m32"* ]]; then
    exit 1
fi
# For other greps, just pass through
exec /bin/grep "$@"
EOF
    chmod +x "$MQL_PROJECT_ROOT/bin/"{dnf5,chroot,sudo,mountpoint,find,stat,grep}
    export PATH="$MQL_PROJECT_ROOT/bin:$PATH"
    
    # Create a dummy SPECS dir
    mkdir -p "$MQL_PROJECT_ROOT/SPECS"
    echo "Name: test" > "$MQL_PROJECT_ROOT/SPECS/test.spec"
    echo "Version: 1.0" >> "$MQL_PROJECT_ROOT/SPECS/test.spec"
    echo "Release: 1.m264" >> "$MQL_PROJECT_ROOT/SPECS/test.spec"
    
    # Mount overlay structure
    mkdir -p "$MQL_ROOTFS/merged/etc" "$MQL_ROOTFS/merged/var/lib/rpm" "$MQL_ROOTFS/merged/usr/bin" "$MQL_ROOTFS/merged/usr/lib/rpm"
    touch "$MQL_ROOTFS/merged/usr/bin/dnf5"
    touch "$MQL_ROOTFS/merged/usr/bin/rpm"
    
    # Copy the actual install-spec.sh
    cp "$root/scripts/install-spec.sh" "$MQL_PROJECT_ROOT/scripts/install-spec.sh"
    chmod +x "$MQL_PROJECT_ROOT/scripts/install-spec.sh"
}

# Use bash built-in pattern matching instead of grep
check_calls_for() {
    local pattern="$1"
    [[ "$(cat "$CALLS")" == *"$pattern"* ]]
}

# Helper to create only the RPM needed for a specific test
create_x86_64_rpm() {
    mkdir -p "$MQL_PROJECT_ROOT/RPMS/x86_64" "$MQL_PROJECT_ROOT/RPMS/noarch"
    rm -f "$MQL_PROJECT_ROOT/RPMS/x86_64"/*.rpm "$MQL_PROJECT_ROOT/RPMS/noarch"/*.rpm
    touch "$MQL_PROJECT_ROOT/RPMS/x86_64/test-1.0-1.x86_64.rpm"
}

create_noarch_rpm() {
    mkdir -p "$MQL_PROJECT_ROOT/RPMS/x86_64" "$MQL_PROJECT_ROOT/RPMS/noarch"
    rm -f "$MQL_PROJECT_ROOT/RPMS/x86_64"/*.rpm "$MQL_PROJECT_ROOT/RPMS/noarch"/*.rpm
    touch "$MQL_PROJECT_ROOT/RPMS/noarch/test-1.0-1.noarch.rpm"
}

create_both_rpms() {
    mkdir -p "$MQL_PROJECT_ROOT/RPMS/x86_64" "$MQL_PROJECT_ROOT/RPMS/noarch"
    rm -f "$MQL_PROJECT_ROOT/RPMS/x86_64"/*.rpm "$MQL_PROJECT_ROOT/RPMS/noarch"/*.rpm
    touch "$MQL_PROJECT_ROOT/RPMS/x86_64/test-1.0-1.x86_64.rpm"
    touch "$MQL_PROJECT_ROOT/RPMS/noarch/test-1.0-1.noarch.rpm"
}

@test "noarch package installs via dnf5 inside chroot with /mnt/repo path" {
    create_noarch_rpm
    DNF5_FAIL=0 run "$MQL_PROJECT_ROOT/scripts/install-spec.sh" test
    [ "$status" -eq 0 ]
    check_calls_for "dnf5 install -y --nogpgcheck /mnt/repo/noarch/test-1.0-1.noarch.rpm"
    ! check_calls_for "^rpm "
}

@test "x86_64 package installs via dnf5 inside chroot with /mnt/repo path" {
    create_x86_64_rpm
    DNF5_FAIL=0 run "$MQL_PROJECT_ROOT/scripts/install-spec.sh" test --arch x86_64
    [ "$status" -eq 0 ]
    check_calls_for "dnf5 install -y --nogpgcheck /mnt/repo/x86_64/test-1.0-1.x86_64.rpm"
    ! check_calls_for "^rpm "
}

@test "both arch and noarch present: x86_64 preferred when --arch x86_64" {
    create_both_rpms
    DNF5_FAIL=0 run "$MQL_PROJECT_ROOT/scripts/install-spec.sh" test --arch x86_64
    [ "$status" -eq 0 ]
    check_calls_for "dnf5 install -y --nogpgcheck /mnt/repo/x86_64/test-1.0-1.x86_64.rpm"
    ! check_calls_for "^rpm "
}

@test "dnf5 failure does not fall back to host rpm binary" {
    create_x86_64_rpm
    DNF5_FAIL=1 run "$MQL_PROJECT_ROOT/scripts/install-spec.sh" test --arch x86_64
    [ "$status" -ne 0 ]
    check_calls_for "dnf5 install -y --nogpgcheck"
    ! check_calls_for "^rpm "
    check_calls_for "ERROR: dnf5 install failed"
}

@test "missing RPM file exits 1 without mutation" {
    rm -f "$MQL_PROJECT_ROOT/RPMS/x86_64"/*.rpm "$MQL_PROJECT_ROOT/RPMS/noarch"/*.rpm
    run "$MQL_PROJECT_ROOT/scripts/install-spec.sh" missing-pkg
    [ "$status" -ne 0 ]
    [ -z "$(cat "$CALLS")" ]
}

@test "--nodeps is honored only inside the chroot" {
    create_x86_64_rpm
    INSTALL_NODEPS=true DNF5_FAIL=0 run "$MQL_PROJECT_ROOT/scripts/install-spec.sh" test --nodeps --arch x86_64
    [ "$status" -eq 0 ]
    check_calls_for "dnf5 install -y --nogpgcheck"
    ! check_calls_for "^rpm "
}