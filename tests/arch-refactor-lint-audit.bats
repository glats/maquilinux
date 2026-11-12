#!/usr/bin/env bats
# Tests for the arch refactor of lib/lint.sh, lib/audit.sh and
# scripts/acceptance-test.sh: the three files take their architectures from
# the table of lib/arch.sh instead of naming them themselves.
#
# A fork that adds a row to the table gets the filesystem rules, the audit
# paths and the acceptance check of its architecture without touching these
# files, so the tests below use a fork row of their own to prove it.

# The fork rows are exported per test on purpose: every bats test runs in
# its own subshell, so the extra rows never leak into the official ones.
# shellcheck disable=SC2030,SC2031

# The fork row of the tests: an architecture of its own, with a library
# directory and a dynamic linker of its own.
readonly FORK_ROW='aarch64|aarch64-linux-gnu||aarch64|qemu-system-aarch64|bios uefi|lib|/lib/ld-linux-aarch64.so.1'

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    export MQL_PROJECT_ROOT="$ROOT"

    # The table, to derive the expectations from it
    # shellcheck source=/dev/null
    source "$ROOT/lib/arch.sh"

    # A stub rpm on PATH: it serves canned file lists, so no rpm is needed.
    BIN="$BATS_TEST_TMPDIR/bin"
    FIX="$BATS_TEST_TMPDIR/rpms"
    mkdir -p "$BIN" "$FIX"
    cat > "$BIN/rpm" <<'EOF'
#!/usr/bin/env bash
# Stub: rpm -qp --qf '%{ARCH}' <f>  |  rpm -qlp <f>
f="${@: -1}"
case "$1" in
    -qp) cat "$f.arch" ;;
    -qlp) cat "$f.files" ;;
    *) exit 2 ;;
esac
EOF
    chmod +x "$BIN/rpm"

    # A stub mql on PATH: the acceptance test asks the chroot whether the
    # library directories exist. The stub reports every directory as
    # missing, so the check lists the directories it expects.
    cat > "$BIN/mql" <<'EOF'
#!/usr/bin/env bash
# Stub: mql chroot --exec <command>
cmd="${3-}"
case "$cmd" in
    true) exit 0 ;;
    "rpm -ql"*) printf '%s\n' "/usr/lib/x86_64-linux-gnu/libfoo.so.1" ;;
    "rpm -q"*) exit 0 ;;
    "rpm -V"*) exit 0 ;;
    ldd*) printf '%s\n' "linux-vdso.so.1 => /lib64/ld-linux-x86-64.so.2 (0x0000)" ;;
    "test -d"*) printf 'no\n' ;;
    *) exit 0 ;;
esac
EOF
    chmod +x "$BIN/mql"
    export PATH="$BIN:$PATH"
}

# code_without_comments <file>
# The file without its comments. The names of the architectures may stay in
# the comments, the code must not name them.
code_without_comments() {
    sed -E 's/(^|[[:space:]])#.*$//' "$1"
}

# make_rpm <name> <arch> <path>...
make_rpm() {
    local name="$1" arch="$2"
    shift 2
    : > "$FIX/$name.rpm"
    printf '%s' "$arch" > "$FIX/$name.rpm.arch"
    printf '%s\n' "$@" > "$FIX/$name.rpm.files"
}

# ---------------------------------------------------------------------------
# The table is the source of the architectures
# ---------------------------------------------------------------------------

@test "the three files load the architecture table" {
    local file
    for file in "$ROOT/lib/lint.sh" "$ROOT/lib/audit.sh" "$ROOT/scripts/acceptance-test.sh"; do
        run grep -c 'lib/arch.sh' "$file"
        [ "$status" -eq 0 ]
        [ "$output" -gt 0 ]
    done
}

@test "the three files name no architecture themselves" {
    local file hits
    for file in "$ROOT/lib/lint.sh" "$ROOT/lib/audit.sh" "$ROOT/scripts/acceptance-test.sh"; do
        hits="$(code_without_comments "$file" | grep -nE 'x86_64|i686|i386' || true)"
        [ -z "$hits" ]
    done
}

@test "the three files name no library directory themselves" {
    local file hits
    for file in "$ROOT/lib/lint.sh" "$ROOT/lib/audit.sh" "$ROOT/scripts/acceptance-test.sh"; do
        hits="$(code_without_comments "$file" | grep -nE '/lib64|/lib32' || true)"
        [ -z "$hits" ]
    done
}

# ---------------------------------------------------------------------------
# The lint rules keep their verdicts
# ---------------------------------------------------------------------------

@test "a package of an architecture may install into its own triplet" {
    make_rpm own x86_64 /usr/lib/x86_64-linux-gnu/libz.so.1
    run "$ROOT/mql" lint fhs "$FIX/own.rpm"
    [ "$status" -eq 0 ]
    [[ "$output" == *"0 violation"* ]]
}

@test "a package of an architecture may not install into the triplet of another" {
    make_rpm cross x86_64 /usr/lib/i386-linux-gnu/libz.so.1
    run "$ROOT/mql" lint fhs "$FIX/cross.rpm"
    [ "$status" -eq 1 ]
    [[ "$output" == *"cross.rpm: FHS-TRIPLET: /usr/lib/i386-linux-gnu/libz.so.1"* ]]
}

@test "the 32 bit side may not install into the triplet of the 64 bit side" {
    make_rpm cross32 i686 /usr/lib/i386-linux-gnu/libz.so.1 /usr/lib/x86_64-linux-gnu/libz.so.1
    run "$ROOT/mql" lint fhs "$FIX/cross32.rpm"
    [ "$status" -eq 1 ]
    [[ "$output" == *"cross32.rpm: FHS-TRIPLET: /usr/lib/x86_64-linux-gnu/libz.so.1"* ]]
    [[ "$output" != *"FHS-TRIPLET: /usr/lib/i386-linux-gnu"* ]]
}

@test "an architecture independent package has no foreign triplet" {
    make_rpm doc noarch /usr/lib/x86_64-linux-gnu/libz.so.1
    run "$ROOT/mql" lint fhs "$FIX/doc.rpm"
    [ "$status" -eq 0 ]
}

@test "the library directories of the distribution are still refused" {
    make_rpm usr64 x86_64 /usr/lib64/libz.so.1
    make_rpm l32 i686 /lib32/libz.so.1 /usr/lib32/libz.so.1
    run "$ROOT/mql" lint fhs "$FIX/usr64.rpm" "$FIX/l32.rpm"
    [ "$status" -eq 1 ]
    [[ "$output" == *"usr64.rpm: FHS-USR-LIB64: /usr/lib64/libz.so.1"* ]]
    [[ "$output" == *"l32.rpm: FHS-LIB32: /lib32/libz.so.1"* ]]
    [[ "$output" == *"l32.rpm: FHS-LIB32: /usr/lib32/libz.so.1"* ]]
}

@test "only the dynamic linker of the table may live in the 64 bit directory" {
    make_rpm loader x86_64 "/$(arch_multilib_lib_dir 64)/$(arch_loader x86_64 | sed 's|.*/||')"
    make_rpm other x86_64 "/$(arch_multilib_lib_dir 64)/libother.so.1"
    run "$ROOT/mql" lint fhs "$FIX/loader.rpm" "$FIX/other.rpm"
    [ "$status" -eq 1 ]
    [[ "$output" == *"other.rpm: FHS-LIB64"* ]]
    [[ "$output" != *"loader.rpm:"* ]]
}

# ---------------------------------------------------------------------------
# A fork row is enough
# ---------------------------------------------------------------------------

@test "a fork row gets the triplet rules without a change in the lint" {
    export MQL_ARCH_EXTRA_ROWS="$FORK_ROW"

    # the fork architecture may not install into the triplet of the others
    make_rpm cross aarch64 /usr/lib/x86_64-linux-gnu/libz.so.1
    run "$ROOT/mql" lint fhs "$FIX/cross.rpm"
    [ "$status" -eq 1 ]
    [[ "$output" == *"cross.rpm: FHS-TRIPLET: /usr/lib/x86_64-linux-gnu/libz.so.1"* ]]

    # and it may install into its own
    make_rpm own aarch64 /usr/lib/aarch64-linux-gnu/libz.so.1
    run "$ROOT/mql" lint fhs "$FIX/own.rpm"
    [ "$status" -eq 0 ]
    [[ "$output" == *"0 violation"* ]]
}

@test "a fork row is protected from the architectures of the table" {
    export MQL_ARCH_EXTRA_ROWS="$FORK_ROW"

    make_rpm cross x86_64 /usr/lib/aarch64-linux-gnu/libz.so.1
    run "$ROOT/mql" lint fhs "$FIX/cross.rpm"
    [ "$status" -eq 1 ]
    [[ "$output" == *"cross.rpm: FHS-TRIPLET: /usr/lib/aarch64-linux-gnu/libz.so.1"* ]]
}

@test "the audit takes the architectures of the table" {
    export MQL_ARCH_EXTRA_ROWS="$FORK_ROW"

    run bash -c 'source "$1"; audit_rpm_arches' _ "$ROOT/lib/audit.sh"
    [ "$status" -eq 0 ]
    [[ "$output" == *"aarch64"* ]]
    [[ "$output" == *"noarch"* ]]
}

@test "the acceptance test takes the library directories of the table" {
    export MQL_ARCH_EXTRA_ROWS="$FORK_ROW"

    run "$ROOT/scripts/acceptance-test.sh" bash --arch=aarch64 --json
    [ "$status" -eq 1 ]
    [[ "$output" == *"/usr/lib/aarch64-linux-gnu"* ]]
    [[ "$output" != *"x86_64-linux-gnu"* ]]
}

@test "the acceptance test keeps the library directories of the official architectures" {
    run "$ROOT/scripts/acceptance-test.sh" bash --arch=x86_64 --json
    [ "$status" -eq 1 ]
    [[ "$output" == *"/usr/lib64"* ]]
    [[ "$output" == *"/usr/lib/x86_64-linux-gnu"* ]]

    run "$ROOT/scripts/acceptance-test.sh" bash --arch=i686 --json
    [ "$status" -eq 1 ]
    [[ "$output" == *"/usr/lib/i386-linux-gnu"* ]]
    [[ "$output" != *"/usr/lib64"* ]]
}
