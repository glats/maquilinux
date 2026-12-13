#!/usr/bin/env bats
# scripts/verify-repo-signatures.sh: read-only per-RPM signer report.
# rpm and rpmkeys are stubs that replay output recorded from rpm 4.20.1 against
# RPMs signed with throwaway fixture keys (tests/fixtures/repo-sig).

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$ROOT/scripts/verify-repo-signatures.sh"
    FIX="$ROOT/tests/fixtures/repo-sig"
    W="$BATS_TEST_TMPDIR"
    mkdir -p "$W/bin" "$W/repo/x86_64/stable"
    ln -s "$FIX/stub-rpm" "$W/bin/rpm"
    ln -s "$FIX/stub-rpm" "$W/bin/rpmkeys"
    export REPO_SIG_FIXTURES="$FIX" STUB_LOG="$W/calls"
    : >"$STUB_LOG"
    ONE=0F38C47AFC3059133E4DCF7D2E9258E3C9C5DA0C
    TWO=E33B2A08E4A3C4A041B272D682D549076EE86FC3
}

add_rpm() {
    : >"$W/repo/x86_64/stable/$1.rpm"
}

verify() {
    run env PATH="$W/bin:$PATH" "$SCRIPT" "$@"
}

@test "prints the signing key ID per RPM and a summary by key, exit 0 when all are signed" {
    add_rpm signed-one
    add_rpm signed-two
    verify "$W/repo"
    [ "$status" -eq 0 ]
    [[ "$output" == *$'2E9258E3C9C5DA0C\t'"$W/repo/x86_64/stable/signed-one.rpm"* ]]
    [[ "$output" == *$'82D549076EE86FC3\t'"$W/repo/x86_64/stable/signed-two.rpm"* ]]
    [[ "$output" == *"# summary: 2 RPMs"* ]]
    [[ "$output" == *"#   2E9258E3C9C5DA0C  1"* ]]
    [[ "$output" == *"#   82D549076EE86FC3  1"* ]]
}

@test "an unsigned RPM is reported as UNSIGNED and fails the run" {
    add_rpm signed-one
    add_rpm unsigned
    verify "$W/repo"
    [ "$status" -eq 1 ]
    [[ "$output" == *$'UNSIGNED\t'"$W/repo/x86_64/stable/unsigned.rpm"* ]]
    [[ "$output" == *"#   UNSIGNED  1"* ]]
}

@test "a truncated RPM and a payload digest mismatch are reported as CORRUPT and fail the run" {
    add_rpm corrupt-truncated
    add_rpm corrupt-payload
    verify "$W/repo"
    [ "$status" -eq 1 ]
    [[ "$output" == *$'CORRUPT\t'"$W/repo/x86_64/stable/corrupt-truncated.rpm"* ]]
    [[ "$output" == *$'CORRUPT\t'"$W/repo/x86_64/stable/corrupt-payload.rpm"* ]]
    [[ "$output" == *"#   CORRUPT  2"* ]]
}

@test "--expect passes when every RPM is signed by the key whose low 64 bits match" {
    add_rpm signed-one
    verify --expect "$ONE" "$W/repo"
    [ "$status" -eq 0 ]
}

@test "--expect fails and flags an RPM signed by another key" {
    add_rpm signed-one
    add_rpm signed-two
    verify --expect "$ONE" "$W/repo"
    [ "$status" -eq 1 ]
    [[ "$output" == *$'82D549076EE86FC3\t'"$W/repo/x86_64/stable/signed-two.rpm"$'\tUNEXPECTED'* ]]
    [ "$(grep -c $'\tUNEXPECTED$' <<<"$output")" -eq 1 ]
    [[ "$output" == *"#   unexpected signer: 1"* ]]
}

@test "without --expect a second signer is only reported, not an error" {
    add_rpm signed-one
    add_rpm signed-two
    verify "$W/repo"
    [ "$status" -eq 0 ]
    [[ "$output" != *UNEXPECTED* ]]
}

@test "--expect refuses a short key ID and a malformed fingerprint with exit 2" {
    add_rpm signed-one
    verify --expect 2E9258E3C9C5DA0C "$W/repo"
    [ "$status" -eq 2 ]
    verify --expect "${ONE:0:39}" "$W/repo"
    [ "$status" -eq 2 ]
    [ ! -s "$STUB_LOG" ]
}

@test "an empty tree fails instead of passing vacuously" {
    verify "$W/repo"
    [ "$status" -eq 1 ]
    [[ "$output" == *"no RPM"* ]]
}

@test "a missing directory or no argument is a usage error" {
    verify "$W/does-not-exist"
    [ "$status" -eq 2 ]
    verify
    [ "$status" -eq 2 ]
}

@test "the audit only queries rpm and rpmkeys and leaves the tree byte-for-byte unchanged" {
    add_rpm signed-one
    add_rpm unsigned
    before="$(cd "$W/repo" && find . -type f -o -type d | sort | xargs -d '\n' stat -c '%n %s %Y')"
    verify "$W/repo"
    after="$(cd "$W/repo" && find . -type f -o -type d | sort | xargs -d '\n' stat -c '%n %s %Y')"
    [ "$before" = "$after" ]
    run grep -vE '^(rpm -qp --nosignature --qf |rpmkeys -Kv )' "$STUB_LOG"
    [ -z "$output" ]
}

@test "the script never invokes a signing or key-handling tool" {
    run grep -nE '\b(gpg|rpmsign|gpgconf)\b|--import|--addsign|--resign' "$SCRIPT"
    [ "$status" -ne 0 ]
}
