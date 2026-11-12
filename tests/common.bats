#!/usr/bin/env bats
# Tests for lib/common.sh: the core dependency check must not depend on
# external tools and must not warn about the bash version on a host that
# has no 'bc' installed.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    W="$BATS_TEST_TMPDIR"
}

# shadow_bc <dir>
# Installs a 'bc' stub that records every invocation and fails. Prepending
# it to PATH makes the outcome of the check independent of whether the host
# has a working 'bc'.
shadow_bc() {
    mkdir -p "$1"
    cat > "$1/bc" <<EOF
#!/bin/sh
echo "invoked" >> "$W/bc-invocations"
exit 127
EOF
    chmod +x "$1/bc"
}

@test "the bash version check does not call bc" {
    shadow_bc "$W/stub"
    : > "$W/bc-invocations"
    printf 'See `lib/lint.sh`.\n' > "$W/ok.md"
    run env PATH="$W/stub:$PATH" "$ROOT/mql" lint docs "$W/ok.md"
    [ "$status" -eq 0 ]
    [ ! -s "$W/bc-invocations" ]
}

@test "no bash version warning is printed when bash is 5 or newer" {
    shadow_bc "$W/stub"
    printf 'See `lib/lint.sh`.\n' > "$W/ok.md"
    run env PATH="$W/stub:$PATH" "$ROOT/mql" lint docs "$W/ok.md"
    [ "$status" -eq 0 ]
    [[ "$output" != *"bash version"* ]]
    [[ "$output" == *"lint docs: 1 file(s), 0 violation(s)"* ]]
}

@test "the version check still warns for a bash older than 5" {
    run bash -c 'source "$1"; check_bash_version 4 4' _ "$ROOT/lib/common.sh"
    [ "$status" -eq 0 ]
    [[ "$output" == *"bash version 4.4 detected"* ]]
}

@test "the version check stays quiet for bash 5 and newer" {
    run bash -c 'source "$1"; check_bash_version 5 3' _ "$ROOT/lib/common.sh"
    [ "$status" -eq 0 ]
    [[ "$output" != *"bash version"* ]]
}
