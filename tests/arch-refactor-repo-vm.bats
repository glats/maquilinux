#!/usr/bin/env bats
# Tests for the arch refactor of lib/repo.sh, lib/vm.sh and lib/build.sh:
# the three files take their architectures from the table of lib/arch.sh
# instead of naming them themselves.
#
# A fork that adds a row to the table gets a repository, an emulator and a
# build target without touching these files, so the tests below use a fork
# row of their own to prove it.

# The fork rows are exported per test on purpose: every bats test runs in its
# own subshell, so the extra rows never leak into the official ones.
# shellcheck disable=SC2030,SC2031

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    export MQL_PROJECT_ROOT="$ROOT"

    # The table, to derive the expectations from it
    # shellcheck source=/dev/null
    source "$ROOT/lib/arch.sh"

    # A project root of its own: the tests must not touch the RPMS/ directory
    # of the repository and must not need a chroot.
    SANDBOX="$BATS_TEST_TMPDIR/project"
    rm -rf "$SANDBOX"
    mkdir -p "$SANDBOX/RPMS" "$SANDBOX/SPECS"
    ln -s "$ROOT/lib" "$SANDBOX/lib"

    # A createrepo_c of its own: it records the directory it was given.
    BIN="$BATS_TEST_TMPDIR/bin"
    mkdir -p "$BIN"
    CREATEREPO_LOG="$BATS_TEST_TMPDIR/createrepo.log"
    : > "$CREATEREPO_LOG"
    export CREATEREPO_LOG
    cat > "$BIN/createrepo_c" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "${CREATEREPO_LOG:?}"
EOF
    chmod +x "$BIN/createrepo_c"
    export PATH="$BIN:$PATH"

    # The emulator of the test: it records the arguments it was called with.
    QEMU_LOG="$BATS_TEST_TMPDIR/qemu.log"
    : > "$QEMU_LOG"
    export QEMU_LOG
    cat > "$SANDBOX/fake-qemu" <<'EOF'
#!/usr/bin/env bash
printf 'qemu %s\n' "$*" >> "${QEMU_LOG:?}"
EOF
    chmod +x "$SANDBOX/fake-qemu"
}

# code_without_comments <file>
# The file without its comments. The names of the architectures may stay in
# the comments, the code must not name them.
code_without_comments() {
    sed -E 's/(^|[[:space:]])#.*$//' "$1"
}

# first_arch - the first architecture of the table.
first_arch() {
    local list
    list="$(arch_list)"
    printf '%s\n' "${list%%$'\n'*}"
}

# fake_find_tool - a find_tool that hands out the emulator of the test and
# records the name it was asked for.
fake_find_tool() {
    find_tool() {
        printf 'tool %s\n' "$1" >> "${QEMU_LOG:?}"
        printf '%s\n' "$SANDBOX/fake-qemu"
    }
}

# ---------------------------------------------------------------------------
# The table is the source of the architectures
# ---------------------------------------------------------------------------

@test "the three files load the architecture table" {
    local file
    for file in repo.sh vm.sh build.sh; do
        run grep -c 'lib/arch.sh' "$ROOT/lib/$file"
        [ "$status" -eq 0 ]
        [ "$output" -gt 0 ]
    done
}

@test "the three files name no architecture themselves" {
    local file hits
    for file in repo.sh vm.sh build.sh; do
        hits="$(code_without_comments "$ROOT/lib/$file" | grep -nE 'x86_64|i686|i386' || true)"
        [ -z "$hits" ]
    done
}

# ---------------------------------------------------------------------------
# The repository follows the table
# ---------------------------------------------------------------------------

@test "the repository update visits the repository of every architecture of the table" {
    export MQL_ARCH_EXTRA_ROWS='aarch64|aarch64-linux-gnu||aarch64|qemu-system-aarch64|bios uefi'
    mkdir -p "$SANDBOX/RPMS/x86_64" "$SANDBOX/RPMS/i686" "$SANDBOX/RPMS/aarch64"
    export MQL_PROJECT_ROOT="$SANDBOX"
    # shellcheck source=/dev/null
    source "$ROOT/lib/repo.sh"

    run mql_repo_update
    [ "$status" -eq 0 ]

    run cat "$CREATEREPO_LOG"
    [ "$status" -eq 0 ]
    [[ "$output" == *"$SANDBOX/RPMS/x86_64"* ]]
    [[ "$output" == *"$SANDBOX/RPMS/i686"* ]]
    [[ "$output" == *"$SANDBOX/RPMS/aarch64"* ]]
}

@test "the repository update takes one architecture of the table" {
    export MQL_ARCH_EXTRA_ROWS='aarch64|aarch64-linux-gnu||aarch64|qemu-system-aarch64|bios uefi'
    mkdir -p "$SANDBOX/RPMS/x86_64" "$SANDBOX/RPMS/i686" "$SANDBOX/RPMS/aarch64"
    export MQL_PROJECT_ROOT="$SANDBOX"
    # shellcheck source=/dev/null
    source "$ROOT/lib/repo.sh"

    run mql_repo_update aarch64
    [ "$status" -eq 0 ]

    run cat "$CREATEREPO_LOG"
    [[ "$output" == *"$SANDBOX/RPMS/aarch64"* ]]
    [[ "$output" != *"$SANDBOX/RPMS/x86_64"* ]]
    [[ "$output" != *"$SANDBOX/RPMS/i686"* ]]
}

@test "the repository update takes the directory the table declares" {
    export MQL_PROJECT_ROOT="$SANDBOX"
    mkdir -p "$SANDBOX/RPMS/i686"
    # shellcheck source=/dev/null
    source "$ROOT/lib/repo.sh"

    # i386 is an accepted spelling of i686, whose directory is RPMS/i686
    run mql_repo_update i386
    [ "$status" -eq 0 ]

    run cat "$CREATEREPO_LOG"
    [[ "$output" == *"$SANDBOX/RPMS/i686"* ]]
}

@test "the repository update rejects an unknown architecture" {
    export MQL_PROJECT_ROOT="$SANDBOX"
    # shellcheck source=/dev/null
    source "$ROOT/lib/repo.sh"

    run mql_repo_update bogus
    [ "$status" -ne 0 ]
    [[ "$output" == *"bogus"* ]]

    # and nothing was refreshed
    run cat "$CREATEREPO_LOG"
    [ -z "$output" ]
}

@test "the repository usage lists the architectures of the table" {
    export MQL_PROJECT_ROOT="$ROOT"
    # shellcheck source=/dev/null
    source "$ROOT/lib/repo.sh"

    run mql_repo --help
    [ "$status" -ne 0 ]

    local a
    while IFS= read -r a; do
        [[ "$output" == *"$a"* ]]
    done < <(arch_list)
}

# ---------------------------------------------------------------------------
# The emulator follows the table
# ---------------------------------------------------------------------------

@test "the VM test boots the emulator of the target architecture" {
    export MQL_ARCH_EXTRA_ROWS='aarch64|aarch64-linux-gnu||aarch64|qemu-system-aarch64|bios uefi'
    export MQL_ARCH=aarch64
    export MQL_PROJECT_ROOT="$SANDBOX"
    touch "$SANDBOX/maquilinux-test.iso"
    # shellcheck source=/dev/null
    source "$ROOT/lib/vm.sh"
    fake_find_tool

    run mql_test_vm
    [ "$status" -eq 0 ]

    run cat "$QEMU_LOG"
    [[ "$output" == *"qemu-system-aarch64"* ]]
    [[ "$output" == *"maquilinux-test.iso"* ]]
}

@test "the VM test boots the emulator of the default architecture" {
    unset MQL_ARCH
    export MQL_PROJECT_ROOT="$SANDBOX"
    touch "$SANDBOX/maquilinux-test.iso"
    # shellcheck source=/dev/null
    source "$ROOT/lib/vm.sh"
    fake_find_tool

    run mql_test_vm
    [ "$status" -eq 0 ]

    local expected
    expected="$(arch_qemu_system "$(first_arch)")"

    run cat "$QEMU_LOG"
    [[ "$output" == *"$expected"* ]]
}

@test "the VM test rejects an unknown architecture" {
    export MQL_ARCH=bogus
    export MQL_PROJECT_ROOT="$SANDBOX"
    touch "$SANDBOX/maquilinux-test.iso"
    # shellcheck source=/dev/null
    source "$ROOT/lib/vm.sh"
    fake_find_tool

    run mql_test_vm
    [ "$status" -ne 0 ]
    [[ "$output" == *"bogus"* ]]
}

# ---------------------------------------------------------------------------
# The build follows the table
# ---------------------------------------------------------------------------

@test "the build usage lists the architectures of the table" {
    export MQL_PROJECT_ROOT="$ROOT"
    # shellcheck source=/dev/null
    source "$ROOT/lib/build.sh"

    run mql_build --help
    [ "$status" -eq 0 ]

    local a
    while IFS= read -r a; do
        [[ "$output" == *"$a"* ]]
    done < <(arch_list)
}

@test "the build info falls back to the default architecture of the table" {
    export MQL_PROJECT_ROOT="$SANDBOX"
    printf 'Name: demo\nVersion: 1\nRelease: 1\nSummary: demo\nLicense: MIT\n' \
        > "$SANDBOX/SPECS/demo.spec"
    # shellcheck source=/dev/null
    source "$ROOT/lib/build.sh"

    run show_spec_info demo
    [ "$status" -eq 0 ]
    [[ "$output" == *"BuildArch: $(first_arch)"* ]]
}

@test "the build info keeps the BuildArch of the spec" {
    export MQL_PROJECT_ROOT="$SANDBOX"
    printf 'Name: demo\nVersion: 1\nRelease: 1\nSummary: demo\nLicense: MIT\nBuildArch: %s\n' \
        "$(first_arch)" > "$SANDBOX/SPECS/demo.spec"
    # shellcheck source=/dev/null
    source "$ROOT/lib/build.sh"

    run show_spec_info demo
    [ "$status" -eq 0 ]
    [[ "$output" == *"BuildArch: $(first_arch)"* ]]
}
