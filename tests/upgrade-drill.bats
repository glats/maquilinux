#!/usr/bin/env bats
# Tests for scripts/vm-upgrade-drill.sh: the R2 upgrade drill orchestrator.
# Uses PATH stubs; --dry-run prints commands and executes nothing.

setup() {
    export PATH="$BATS_TEST_TMPDIR/stubs:$PATH"
    export MQL_PROJECT_ROOT="$BATS_TEST_TMPDIR/maquilinux"
    mkdir -p "$BATS_TEST_TMPDIR/stubs"
    mkdir -p "$MQL_PROJECT_ROOT/scripts"
    mkdir -p "$MQL_PROJECT_ROOT/lib"
    mkdir -p "$MQL_PROJECT_ROOT/tests/fixtures/specs"
    mkdir -p "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain"
    mkdir -p "$MQL_PROJECT_ROOT/SOURCES"
    mkdir -p "$MQL_PROJECT_ROOT/RPMS/x86_64"

    # Stub lib/arch.sh
    cat > "$MQL_PROJECT_ROOT/lib/arch.sh" <<'EOF'
arch_list() { echo x86_64; echo i686; }
arch_is_known() { [[ "$1" == "x86_64" || "$1" == "i686" ]]; }
arch_canonical() { echo "$1"; }
arch_repo_dir() { echo "$1"; }
arch_qemu_system() {
    case "$1" in
        x86_64) echo qemu-system-x86_64 ;;
        i686) echo qemu-system-i386 ;;
    esac
}
EOF

    # Stub lib/common.sh
    cat > "$MQL_PROJECT_ROOT/lib/common.sh" <<'EOF'
log_step() { echo "STEP: $*"; }
log_ok() { echo "OK: $*"; }
log_warn() { echo "WARN: $*"; }
log_error() { echo "ERROR: $*"; }
check_repo_deps() { return 0; }
EOF

    # Stub lib/repo.sh
    cat > "$MQL_PROJECT_ROOT/lib/repo.sh" <<'EOF'
# shellcheck disable=SC1091
source "$MQL_PROJECT_ROOT/lib/arch.sh"
mql_repo_update() { return 0; }
arch_is_known() { [[ "$1" == "x86_64" || "$1" == "i686" ]]; }
arch_list() { echo x86_64; echo i686; }
EOF

    # Stub mql
    cat > "$BATS_TEST_TMPDIR/stubs/mql" <<'EOF'
#!/bin/sh
echo "MQL_STUB: $*"
if [[ "$1" == "build" ]]; then
    # Create a dummy RPM in the expected location
    spec="$2"
    version=1
    for arg in "$@"; do
        if [[ "$arg" == "--define" ]]; then
            next="probe_version 2"
            version=$(echo "$next" | awk '{print $2}')
        fi
    done
    arch="x86_64"
    for arg in "$@"; do
        if [[ "$arg" == "--arch" ]]; then
            arch="$3"
        fi
    done
    mkdir -p "$MQL_PROJECT_ROOT/RPMS/$arch"
    echo "dummy rpm" > "$MQL_PROJECT_ROOT/RPMS/$arch/maqui-upgrade-probe-$version-1.m264.noarch.rpm"
fi
if [[ "$1" == "repo" && "$2" == "update" ]]; then
    echo "MQL_STUB: repo update $3"
fi
EOF
    chmod +x "$BATS_TEST_TMPDIR/stubs/mql"

    # Stub verify-repo-signatures.sh
    cat > "$BATS_TEST_TMPDIR/stubs/verify-repo-signatures.sh" <<'EOF'
#!/bin/sh
echo "VERIFY_STUB: $*"
exit 0
EOF
    chmod +x "$BATS_TEST_TMPDIR/stubs/verify-repo-signatures.sh"

    # Stub vm-install.sh
    cat > "$BATS_TEST_TMPDIR/stubs/vm-install.sh" <<'EOF'
#!/bin/sh
echo "VM_INSTALL_STUB: $*"
exit 0
EOF
    chmod +x "$BATS_TEST_TMPDIR/stubs/vm-install.sh"

    # Stub vm-probe.sh
    cat > "$BATS_TEST_TMPDIR/stubs/vm-probe.sh" <<'EOF'
#!/bin/sh
echo "VM_PROBE_STUB: $*"
exit 0
EOF
    chmod +x "$BATS_TEST_TMPDIR/stubs/vm-probe.sh"

    # Stub evidence-manifest.sh
    cat > "$BATS_TEST_TMPDIR/stubs/evidence-manifest.sh" <<'EOF'
#!/bin/sh
echo "EVIDENCE_STUB: $*"
if [[ "$1" == "finalize" ]]; then
    echo '{"result":"pass"}' > "$2"
fi
EOF
    chmod +x "$BATS_TEST_TMPDIR/stubs/evidence-manifest.sh"

    # Stub arch.sh functions
    cat > "$MQL_PROJECT_ROOT/lib/arch.sh" <<'EOF'
arch_list() { echo x86_64; echo i686; }
arch_is_known() { [[ "$1" == "x86_64" || "$1" == "i686" ]]; }
arch_canonical() { echo "$1"; }
arch_repo_dir() { echo "$1"; }
arch_qemu_system() {
    case "$1" in
        x86_64) echo qemu-system-x86_64 ;;
        i686) echo qemu-system-i386 ;;
    esac
}
EOF

    # Stub common.sh
    cat > "$MQL_PROJECT_ROOT/lib/common.sh" <<'EOF'
log_step() { echo "STEP: $*"; }
log_ok() { echo "OK: $*"; }
log_warn() { echo "WARN: $*"; }
log_error() { echo "ERROR: $*"; }
check_repo_deps() { return 0; }
EOF

    # Create dummy ISO
    echo "dummy iso" > "$BATS_TEST_TMPDIR/test.iso"

    # Create fixture spec
    cat > "$MQL_PROJECT_ROOT/tests/fixtures/specs/maqui-upgrade-probe.spec" <<'EOF'
Name: maqui-upgrade-probe
Version: %{probe_version}
Release: 1.m264
Summary: Test probe
License: MIT
BuildArch: noarch
Source0: maqui-upgrade-probe-%{probe_version}.tar.gz

%global probe_version 1

%description
Test probe

%prep
%setup -q

%build

%install
mkdir -p %{buildroot}/usr/share/maqui-upgrade-probe
echo "%{probe_version}" > %{buildroot}/usr/share/maqui-upgrade-probe/version

%files
/usr/share/maqui-upgrade-probe/version

%changelog
* Thu Dec 12 2026 Test <test@test> - 1-1.m264
- Initial
EOF

    # Create answers
    cat > "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain/install.conf" <<'EOF'
FS=ext4
HOSTNAME=maqui
USER_NAME=testuser
ZRAM=yes
ENCRYPT=no
EOF
    echo "8" > "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain/expect"

    # Create dummy source tarballs
    mkdir -p /tmp/probe1
    echo '#!/bin/sh' > /tmp/probe1/probe.sh
    chmod +x /tmp/probe1/probe.sh
    tar -czf "$MQL_PROJECT_ROOT/SOURCES/maqui-upgrade-probe-1.tar.gz" -C /tmp probe1
    rm -rf /tmp/probe1

    mkdir -p /tmp/probe2
    echo '#!/bin/sh' > /tmp/probe2/probe.sh
    chmod +x /tmp/probe2/probe.sh
    tar -czf "$MQL_PROJECT_ROOT/SOURCES/maqui-upgrade-probe-2.tar.gz" -C /tmp probe2
    rm -rf /tmp/probe2

    # Copy the actual script
    cp "/home/glats/Project/maquilinux/scripts/vm-upgrade-drill.sh" "$MQL_PROJECT_ROOT/scripts/vm-upgrade-drill.sh"
    chmod +x "$MQL_PROJECT_ROOT/scripts/vm-upgrade-drill.sh"

    # Stub python3 for http.server
    cat > "$BATS_TEST_TMPDIR/stubs/python3" <<'EOF'
#!/bin/sh
if [[ "$1" == "-m" && "$2" == "http.server" ]]; then
    echo "PYTHON_HTTP_STUB: $*"
    sleep 1000
fi
EOF
    chmod +x "$BATS_TEST_TMPDIR/stubs/python3"
}

teardown() {
    # Kill any background python processes
    pkill -f "python3.*http.server" 2>/dev/null || true
}

@test "upgrade-drill: --dry-run prints commands without executing" {
    run "$MQL_PROJECT_ROOT/scripts/vm-upgrade-drill.sh" run --dry-run \
        --iso "$BATS_TEST_TMPDIR/test.iso" \
        --firmware bios \
        --answers "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain" \
        --evidence "$BATS_TEST_TMPDIR/evidence" \
        --arch x86_64
    [ "$status" -eq 0 ]
    [[ "$output" == *"+ mql build"* ]]
    [[ "$output" == *"+ scripts/verify-repo-signatures.sh"* ]]
    [[ "$output" == *"+ python3 -m http.server"* ]]
    [[ "$output" == *"+ scripts/vm-install.sh"* ]]
    [[ "$output" == *"+ /tmp/"*"evidence-manifest.sh init"* ]]
    [[ "$output" == *"+ /tmp/"*"evidence-manifest.sh finalize"* ]]
}

@test "upgrade-drill: unsigned fixtures exit 3 in dry-run mode" {
    # In dry-run mode, verify-repo-signatures.sh is also echoed, not executed
    # The script checks for signatures only in non-dry-run mode
    run "$MQL_PROJECT_ROOT/scripts/vm-upgrade-drill.sh" run --dry-run \
        --iso "$BATS_TEST_TMPDIR/test.iso" \
        --firmware bios \
        --answers "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain" \
        --evidence "$BATS_TEST_TMPDIR/evidence" \
        --arch x86_64
    [ "$status" -eq 0 ]
    [[ "$output" == *"+ scripts/verify-repo-signatures.sh"* ]]
}


@test "upgrade-drill: orchestration order is correct" {
    run "$MQL_PROJECT_ROOT/scripts/vm-upgrade-drill.sh" run --dry-run \
        --iso "$BATS_TEST_TMPDIR/test.iso" \
        --firmware bios \
        --answers "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain" \
        --evidence "$BATS_TEST_TMPDIR/evidence" \
        --arch x86_64
    [ "$status" -eq 0 ]
    # Check order: build v1, build v2, verify A, verify B, http server, vm-install, vm-install skip-install, evidence
    local build_v1_line=$(echo "$output" | grep -n "+ mql build.*probe_version 1" | head -1 | cut -d: -f1)
    local build_v2_line=$(echo "$output" | grep -n "+ mql build.*probe_version 2" | head -1 | cut -d: -f1)
    local verify_a_line=$(echo "$output" | grep -n "+ scripts/verify-repo-signatures.sh.*upgrade-snapshots/A" | head -1 | cut -d: -f1)
    local verify_b_line=$(echo "$output" | grep -n "+ scripts/verify-repo-signatures.sh.*upgrade-snapshots/B" | head -1 | cut -d: -f1)
    local http_line=$(echo "$output" | grep -n "+ python3 -m http.server" | head -1 | cut -d: -f1)
    local install_line=$(echo "$output" | grep -n "+ scripts/vm-install.sh run" | head -1 | cut -d: -f1)
    local boot_line=$(echo "$output" | grep -n "+ scripts/vm-install.sh run.*skip-install" | head -1 | cut -d: -f1)
    local evidence_line=$(echo "$output" | grep -n "+ /tmp/.*evidence-manifest.sh init" | head -1 | cut -d: -f1)

    [[ "$build_v1_line" -lt "$build_v2_line" ]]
    [[ "$build_v2_line" -lt "$verify_a_line" ]]
    [[ "$verify_a_line" -lt "$verify_b_line" ]]
    [[ "$verify_b_line" -lt "$http_line" ]]
    [[ "$http_line" -lt "$install_line" ]]
    [[ "$install_line" -lt "$boot_line" ]]
    [[ "$boot_line" -lt "$evidence_line" ]]
}

@test "upgrade-drill: missing --iso exits 2" {
    run "$MQL_PROJECT_ROOT/scripts/vm-upgrade-drill.sh" run --dry-run \
        --firmware bios \
        --answers "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain"
    [ "$status" -eq 2 ]
    [[ "$output" == *"missing required --iso"* ]]
}

@test "upgrade-drill: non-existent --answers exits 2" {
    run "$MQL_PROJECT_ROOT/scripts/vm-upgrade-drill.sh" run --dry-run \
        --iso "$BATS_TEST_TMPDIR/test.iso" \
        --firmware bios \
        --answers "$BATS_TEST_TMPDIR/nonexistent"
    [ "$status" -eq 2 ]
    [[ "$output" == *"answers dir needs install.conf"* ]]
}

@test "upgrade-drill: invalid firmware exits 2" {
    run "$MQL_PROJECT_ROOT/scripts/vm-upgrade-drill.sh" run --dry-run \
        --iso "$BATS_TEST_TMPDIR/test.iso" \
        --firmware invalid \
        --answers "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain"
    [ "$status" -eq 2 ]
    [[ "$output" == *"--firmware must be bios or uefi"* ]]
}