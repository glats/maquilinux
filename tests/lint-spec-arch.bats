#!/usr/bin/env bats
# Tests for the SPEC-ARCH warning of `mql lint spec`: a spec that names an
# architecture or a library directory literally only builds on the
# architectures of today. The rule warns about it and never changes the exit
# status, because `lint spec` is blocking in CI.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    W="$BATS_TEST_TMPDIR/specs"
    mkdir -p "$W"
    export MQL_RELEASEVER=26.4
}

# good_spec <file> [release]
good_spec() {
    cat > "$1" <<EOF
%global debug_package %{nil}
Name: foo
Version: 1.0
Release: ${2:-1.m264%{?dist}}
License: MIT
%description
x
%changelog
* Mon Jan 1 2026 Maqui Linux - 1.0-1.m264
- init
EOF
}

# spec_with_sections <file>
# Builds a conforming spec whose extra sections (read from stdin) are placed
# before %changelog, so the sections keep their real position in the file.
spec_with_sections() {
    local file="$1" sections="$BATS_TEST_TMPDIR/sections"
    cat > "$sections"
    good_spec "$file"
    awk -v sections="$sections" '
        /^%changelog$/ && !done {
            while ((getline line < sections) > 0) print line
            done = 1
        }
        { print }
    ' "$file" > "$file.tmp"
    mv "$file.tmp" "$file"
}

# The line of a pattern in a file, to check that the warning names it.
line_of() {
    grep -n -- "$1" "$2" | head -1 | cut -d: -f1
}

# ---------------------------------------------------------------------------
# The warning
# ---------------------------------------------------------------------------

@test "a literal library directory is a warning and the exit status stays 0" {
    spec_with_sections "$W/lib64.spec" <<'EOF'
%files
/usr/lib64/libfoo.so.1
EOF
    run "$ROOT/mql" lint spec "$W/lib64.spec"
    [ "$status" -eq 0 ]
    [[ "$output" == *"0 violation(s)"* ]]
    [[ "$output" == *"lib64.spec:"*"SPEC-ARCH"* ]]
    [[ "$output" == *"lib64"* ]]
}

@test "the warning names the file and the line of the literal" {
    spec_with_sections "$W/line.spec" <<'EOF'
%files
/usr/lib64/libfoo.so.1
EOF
    local line
    line="$(line_of '/usr/lib64' "$W/line.spec")"
    run "$ROOT/mql" lint spec "$W/line.spec"
    [ "$status" -eq 0 ]
    [[ "$output" == *"line.spec:$line: SPEC-ARCH"* ]]
}

@test "a literal architecture in a configure argument is a warning" {
    spec_with_sections "$W/host.spec" <<'EOF'
%build
./configure --host=x86_64-linux-gnu
EOF
    run "$ROOT/mql" lint spec "$W/host.spec"
    [ "$status" -eq 0 ]
    [[ "$output" == *"host.spec:"*"SPEC-ARCH"* ]]
    [[ "$output" == *"x86_64"* ]]
}

@test "a literal architecture in a path is a warning" {
    spec_with_sections "$W/path.spec" <<'EOF'
%install
mkdir -p %{buildroot}/usr/lib/x86_64-linux-gnu
EOF
    run "$ROOT/mql" lint spec "$W/path.spec"
    [ "$status" -eq 0 ]
    [[ "$output" == *"path.spec:"*"SPEC-ARCH"* ]]
}

@test "the macros of the architecture are not flagged" {
    spec_with_sections "$W/macros.spec" <<'EOF'
%install
mkdir -p %{buildroot}%{_libdir}
mkdir -p %{buildroot}%{_libdir}/%{_arch}
EOF
    run "$ROOT/mql" lint spec "$W/macros.spec"
    [ "$status" -eq 0 ]
    [[ "$output" != *"SPEC-ARCH"* ]]
}

@test "an architecture condition is not flagged" {
    spec_with_sections "$W/cond.spec" <<'EOF'
%ifarch x86_64
%global multilibdir /usr/lib/x86_64-linux-gnu
%endif
%if "%{_target_cpu}" == "x86_64"
%global other /usr/lib/x86_64-linux-gnu
%endif
EOF
    run "$ROOT/mql" lint spec "$W/cond.spec"
    [ "$status" -eq 0 ]
    [[ "$output" != *"SPEC-ARCH"* ]]
}

@test "the architecture restrictions of a spec are not flagged" {
    good_spec "$W/excl.spec"
    sed -i '/^License:/a ExclusiveArch: x86_64' "$W/excl.spec"
    sed -i '/^License:/a BuildArch: x86_64' "$W/excl.spec"
    run "$ROOT/mql" lint spec "$W/excl.spec"
    [ "$status" -eq 0 ]
    [[ "$output" != *"SPEC-ARCH"* ]]
}

@test "a comment is not flagged" {
    good_spec "$W/comment.spec"
    sed -i '/^%description/a # the package builds for x86_64 and /usr/lib64' "$W/comment.spec"
    run "$ROOT/mql" lint spec "$W/comment.spec"
    [ "$status" -eq 0 ]
    [[ "$output" != *"SPEC-ARCH"* ]]
}

@test "the changelog is not flagged" {
    good_spec "$W/log.spec"
    sed -i '/^%changelog/a - built for x86_64 and /usr/lib64' "$W/log.spec"
    run "$ROOT/mql" lint spec "$W/log.spec"
    [ "$status" -eq 0 ]
    [[ "$output" != *"SPEC-ARCH"* ]]
}

@test "a warning does not hide a violation" {
    good_spec "$W/both.spec" "1%{?dist}"
    sed -i '/^%description/a mkdir -p /usr/lib64' "$W/both.spec"
    run "$ROOT/mql" lint spec "$W/both.spec"
    [ "$status" -eq 1 ]
    [[ "$output" == *"SPEC-RELEASE"* ]]
    [[ "$output" == *"SPEC-ARCH"* ]]
}

# ---------------------------------------------------------------------------
# The rule reads the architecture table
# ---------------------------------------------------------------------------

@test "the rule takes the architectures of the table" {
    run grep -c 'lib/arch.sh' "$ROOT/lib/lint.sh"
    [ "$status" -eq 0 ]
    [ "$output" -gt 0 ]
}

@test "the rule names no architecture itself" {
    run bash -c 'sed -E "s/(^|[[:space:]])#.*$//" "$1" | grep -nE "x86_64|i686|i386" || true' _ "$ROOT/lib/lint.sh"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "a fork architecture is flagged by its own name" {
    export MQL_ARCH_EXTRA_ROWS='aarch64|aarch64-linux-gnu||aarch64|qemu-system-aarch64|bios uefi'
    spec_with_sections "$W/fork.spec" <<'EOF'
%install
mkdir -p %{buildroot}/usr/lib/aarch64-linux-gnu
EOF
    run "$ROOT/mql" lint spec "$W/fork.spec"
    [ "$status" -eq 0 ]
    [[ "$output" == *"fork.spec:"*"SPEC-ARCH"* ]]
    [[ "$output" == *"aarch64"* ]]
}

# ---------------------------------------------------------------------------
# The repository specs
# ---------------------------------------------------------------------------

@test "a fork library directory is named in a non-blocking warning" {
    export MQL_ARCH_EXTRA_ROWS='aarch64|aarch64-linux-gnu||aarch64|qemu-system-aarch64|bios uefi|lib64-fork|/lib/ld-linux-aarch64.so.1'
    spec_with_sections "$W/fork-dir.spec" <<'EOF'
%files
/usr/lib64-fork/libfoo.so
EOF
    run "$ROOT/mql" lint spec "$W/fork-dir.spec"
    [ "$status" -eq 0 ]
    [[ "$output" == *"SPEC-ARCH: literal lib64-fork; use %{_libdir}"* ]]
    [[ "$output" == *"0 violation(s), 1 warning(s)"* ]]
}

@test "plain lib is never flagged" {
    spec_with_sections "$W/plain.spec" <<'EOF'
%files
/usr/lib/libfoo.so
EOF
    run "$ROOT/mql" lint spec "$W/plain.spec"
    [ "$status" -eq 0 ]
    [[ "$output" != *"SPEC-ARCH"* ]]
}

@test "official rows keep architecture triplet and library warnings" {
    spec_with_sections "$W/official.spec" <<'EOF'
%build
./configure --target=x86_64
./configure --host=i386-linux-gnu
%files
/usr/lib64/libfoo.so
EOF
    run "$ROOT/mql" lint spec "$W/official.spec"
    [ "$status" -eq 0 ]
    [[ "$output" == *"SPEC-ARCH: literal x86_64;"* ]]
    [[ "$output" == *"SPEC-ARCH: literal i386-linux-gnu;"* ]]
    [[ "$output" == *"SPEC-ARCH: literal lib64;"* ]]
    [[ "$output" == *"0 violation(s), 3 warning(s)"* ]]
}

@test "patterns are deduplicated and empty library directories are skipped" {
    export MQL_ARCH_EXTRA_ROWS='aarch64|aarch64-linux-gnu||aarch64|qemu-system-aarch64|bios uefi|lib64|
armv7|arm-linux-gnueabihf||armv7|qemu-system-arm|bios||'
    run env MQL_PROJECT_ROOT="$ROOT" bash -c 'source "$MQL_PROJECT_ROOT/lib/lint.sh"; spec_arch_patterns'
    [ "$status" -eq 0 ]
    [ "$(printf '%s\n' "$output" | grep -cF 'lib64|use %{_libdir}')" -eq 1 ]
    [[ "$output" != *$'\n|use '* ]]
    [[ "$output" != *$'\nlib|use '* ]]
    [ "$(printf '%s\n' "$output" | sort | uniq -d)" = "" ]
}

@test "the repository specs still pass lint spec" {
    run "$ROOT/mql" lint spec
    [ "$status" -eq 0 ]
    [[ "$output" == *"spec(s), 0 violation(s)"* ]]
}
