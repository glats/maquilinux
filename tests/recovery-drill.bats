#!/usr/bin/env bats
# Tests for scripts/vm-recovery-drill.sh: the R2 recovery drill orchestrator.
# Uses PATH stubs; --dry-run prints commands and executes nothing.

setup() {
    export PATH="$BATS_TEST_TMPDIR/stubs:$PATH"
    export MQL_PROJECT_ROOT="$BATS_TEST_TMPDIR/maquilinux"
    mkdir -p "$BATS_TEST_TMPDIR/stubs"
    mkdir -p "$MQL_PROJECT_ROOT/scripts"
    mkdir -p "$MQL_PROJECT_ROOT/lib"
    mkdir -p "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain"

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

    # Stub xorriso
    cat > "$BATS_TEST_TMPDIR/stubs/xorriso" <<'EOF'
#!/bin/sh
echo "XORRISO_STUB: $*"
if [[ "$1" == "-as" && "$2" == "mkisofs" ]]; then
    # Create a dummy output file
    for arg in "$@"; do
        if [[ "$arg" == "-o" ]]; then
            idx=$((++i))
            output="${!idx}"
            echo "dummy probe media" > "$output"
        fi
        ((i++))
    done
fi
EOF
    chmod +x "$BATS_TEST_TMPDIR/stubs/xorriso"

    # Stub vm-probe.sh
    cat > "$BATS_TEST_TMPDIR/stubs/vm-probe.sh" <<'EOF'
#!/bin/sh
echo "VM_PROBE_STUB: $*"
exit 0
EOF
    chmod +x "$BATS_TEST_TMPDIR/stubs/vm-probe.sh"

    # Stub vm-install.sh
    cat > "$BATS_TEST_TMPDIR/stubs/vm-install.sh" <<'EOF'
#!/bin/sh
echo "VM_INSTALL_STUB: $*"
exit 0
EOF
    chmod +x "$BATS_TEST_TMPDIR/stubs/vm-install.sh"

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

    # Create dummy disk image
    echo "dummy disk" > "$BATS_TEST_TMPDIR/disk.qcow2"

    # Create answers
    cat > "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain/install.conf" <<'EOF'
FS=ext4
HOSTNAME=maqui
USER_NAME=testuser
ZRAM=yes
ENCRYPT=no
EOF
    echo "8" > "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain/expect"

    # Copy the actual script
    cp "/home/glats/Project/maquilinux/scripts/vm-recovery-drill.sh" "$MQL_PROJECT_ROOT/scripts/vm-recovery-drill.sh"
    chmod +x "$MQL_PROJECT_ROOT/scripts/vm-recovery-drill.sh"
}

@test "recovery-drill: --dry-run prints commands without executing" {
    run "$MQL_PROJECT_ROOT/scripts/vm-recovery-drill.sh" run --dry-run \
        --iso "$BATS_TEST_TMPDIR/test.iso" \
        --firmware bios \
        --answers "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain" \
        --evidence "$BATS_TEST_TMPDIR/evidence" \
        --disk "$BATS_TEST_TMPDIR/disk.qcow2" \
        --arch x86_64
    [ "$status" -eq 0 ]
    [[ "$output" == *"+ xorriso -as mkisofs -V MAQUI_PROBE"* ]]
    [[ "$output" == *"+ scripts/vm-probe.sh run --iso"* ]]
    [[ "$output" == *"--probe-media"* ]]
    [[ "$output" == *"--disk $BATS_TEST_TMPDIR/disk.qcow2"* ]]
    [[ "$output" == *"+ scripts/vm-install.sh run --iso"* ]]
    [[ "$output" == *"--skip-install"* ]]
    [[ "$output" == *"+ /tmp/"*"evidence-manifest.sh init"* ]]
    [[ "$output" == *"+ /tmp/"*"evidence-manifest.sh finalize"* ]]
}

@test "recovery-drill: missing --iso exits 2" {
    run "$MQL_PROJECT_ROOT/scripts/vm-recovery-drill.sh" run --dry-run \
        --firmware bios \
        --answers "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain" \
        --disk "$BATS_TEST_TMPDIR/disk.qcow2"
    [ "$status" -eq 2 ]
    [[ "$output" == *"missing required --iso"* ]]
}

@test "recovery-drill: missing --disk exits 2" {
    run "$MQL_PROJECT_ROOT/scripts/vm-recovery-drill.sh" run --dry-run \
        --iso "$BATS_TEST_TMPDIR/test.iso" \
        --firmware bios \
        --answers "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain"
    [ "$status" -eq 2 ]
    [[ "$output" == *"missing required --disk"* ]]
}

@test "recovery-drill: non-existent --answers exits 2" {
    run "$MQL_PROJECT_ROOT/scripts/vm-recovery-drill.sh" run --dry-run \
        --iso "$BATS_TEST_TMPDIR/test.iso" \
        --firmware bios \
        --disk "$BATS_TEST_TMPDIR/disk.qcow2" \
        --answers "$BATS_TEST_TMPDIR/nonexistent"
    [ "$status" -eq 2 ]
    [[ "$output" == *"answers dir needs install.conf"* ]]
}

@test "recovery-drill: invalid firmware exits 2" {
    run "$MQL_PROJECT_ROOT/scripts/vm-recovery-drill.sh" run --dry-run \
        --iso "$BATS_TEST_TMPDIR/test.iso" \
        --firmware invalid \
        --answers "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain" \
        --disk "$BATS_TEST_TMPDIR/disk.qcow2"
    [ "$status" -eq 2 ]
    [[ "$output" == *"--firmware must be bios or uefi"* ]]
}

@test "recovery-drill: missing disk image exits 2" {
    run "$MQL_PROJECT_ROOT/scripts/vm-recovery-drill.sh" run --dry-run \
        --iso "$BATS_TEST_TMPDIR/test.iso" \
        --firmware bios \
        --answers "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain" \
        --disk "$BATS_TEST_TMPDIR/nonexistent.qcow2"
    [ "$status" -eq 2 ]
    [[ "$output" == *"disk image not found"* ]]
}

@test "recovery-drill: orchestration order is correct" {
    run "$MQL_PROJECT_ROOT/scripts/vm-recovery-drill.sh" run --dry-run \
        --iso "$BATS_TEST_TMPDIR/test.iso" \
        --firmware bios \
        --answers "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain" \
        --evidence "$BATS_TEST_TMPDIR/evidence" \
        --disk "$BATS_TEST_TMPDIR/disk.qcow2" \
        --arch x86_64
    [ "$status" -eq 0 ]
    # Check order: xorriso, vm-probe, vm-install, evidence
    local xorriso_line=$(echo "$output" | grep -n "+ xorriso -as mkisofs" | head -1 | cut -d: -f1)
    local probe_line=$(echo "$output" | grep -n "+ scripts/vm-probe.sh run" | head -1 | cut -d: -f1)
    local install_line=$(echo "$output" | grep -n "+ scripts/vm-install.sh run" | head -1 | cut -d: -f1)
    local evidence_line=$(echo "$output" | grep -n "+ /tmp/.*evidence-manifest.sh init" | head -1 | cut -d: -f1)

    [[ "$xorriso_line" -lt "$probe_line" ]]
    [[ "$probe_line" -lt "$install_line" ]]
    [[ "$install_line" -lt "$evidence_line" ]]
}

@test "recovery-drill: manifest includes odd-task master-plan/R2.8" {
    run "$MQL_PROJECT_ROOT/scripts/vm-recovery-drill.sh" run --dry-run \
        --iso "$BATS_TEST_TMPDIR/test.iso" \
        --firmware bios \
        --answers "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain" \
        --evidence "$BATS_TEST_TMPDIR/evidence" \
        --disk "$BATS_TEST_TMPDIR/disk.qcow2" \
        --arch x86_64
    [ "$status" -eq 0 ]
    [[ "$output" == *"master-plan/R2.8"* ]]
}

@test "recovery-drill: --odd-task labels every manifest and phase" {
    run "$MQL_PROJECT_ROOT/scripts/vm-recovery-drill.sh" run --dry-run \
        --iso "$BATS_TEST_TMPDIR/test.iso" \
        --firmware bios \
        --answers "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain" \
        --evidence "$BATS_TEST_TMPDIR/evidence" \
        --disk "$BATS_TEST_TMPDIR/disk.qcow2" \
        --odd-task master-plan/R2.8-dev
    [ "$status" -eq 0 ]
    [[ "$output" != *"--odd-task master-plan/R2.8 "* ]]
    [ "$(grep -c -- '--odd-task master-plan/R2.8-dev' <<<"$output")" -eq 3 ]
}

@test "recovery-drill: the repaired disk is the disk the skip-install boot uses" {
    run "$MQL_PROJECT_ROOT/scripts/vm-recovery-drill.sh" run --dry-run \
        --iso "$BATS_TEST_TMPDIR/test.iso" \
        --firmware bios \
        --answers "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain" \
        --evidence "$BATS_TEST_TMPDIR/evidence" \
        --disk "$BATS_TEST_TMPDIR/disk.qcow2"
    [ "$status" -eq 0 ]
    local link_line install_line
    link_line=$(grep -n "+ ln -sfn $BATS_TEST_TMPDIR/disk.qcow2 $BATS_TEST_TMPDIR/evidence/boot/disk.qcow2" <<<"$output" | cut -d: -f1)
    install_line=$(grep -n '+ scripts/vm-install.sh run' <<<"$output" | cut -d: -f1)
    [ -n "$link_line" ]
    [ "$link_line" -lt "$install_line" ]
}

@test "recovery-drill: vm-probe called with --expect 2" {
    run "$MQL_PROJECT_ROOT/scripts/vm-recovery-drill.sh" run --dry-run \
        --iso "$BATS_TEST_TMPDIR/test.iso" \
        --firmware bios \
        --answers "$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain" \
        --evidence "$BATS_TEST_TMPDIR/evidence" \
        --disk "$BATS_TEST_TMPDIR/disk.qcow2" \
        --arch x86_64
    [ "$status" -eq 0 ]
    [[ "$output" == *"--expect 2"* ]]
}