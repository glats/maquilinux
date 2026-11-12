#!/usr/bin/env bats
# Tests for scripts/promote.sh: promotion of testing candidates to stable is
# gated on a passing evidence manifest for the exact bytes. Fixture repositories
# and manifests are built at test time under $BATS_TEST_TMPDIR; nothing here
# touches the network or a real repository.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    PROMOTE="$ROOT/scripts/promote.sh"
    EVIDENCE="$ROOT/scripts/evidence-manifest.sh"
    REV="0123456789abcdef0123456789abcdef01234567"
    export MQL_EVIDENCE_NOW="2026-11-11T19:00:00Z"

    # A createrepo stub that records its argv to a file, so tests can assert
    # that metadata regeneration ran exactly once with the right arguments.
    export CREATEREPO_LOG="$BATS_TEST_TMPDIR/createrepo.log"
    STUB="$BATS_TEST_TMPDIR/createrepo_c"
    cat > "$STUB" <<'EOF'
#!/bin/sh
printf '%s\n' "$@" >> "$CREATEREPO_LOG"
exit 0
EOF
    chmod +x "$STUB"
    export MQL_CREATEREPO="$STUB"
}

# make_candidate_set <repo-root>
# Builds a fixture repository with two distinct fake .rpm files in testing.
make_candidate_set() {
    local root="$1"
    mkdir -p "$root/26.04/x86_64/testing"
    printf 'one content\n' > "$root/26.04/x86_64/testing/one.rpm"
    printf 'two content\n' > "$root/26.04/x86_64/testing/two.rpm"
}

# write_manifest <manifest> <kind> <arch> <check-exit> <rpm...>
# Builds and finalizes a manifest covering the given rpm files. A check-exit of
# 0 yields result "pass"; any other value yields result "fail".
write_manifest() {
    local m="$1"; local kind="$2"; local arch="$3"; local exit_code="$4"
    shift 4
    local f
    "$EVIDENCE" init "$m" --kind "$kind" --stage R1 --role builder --arch "$arch" \
        --odd-task cli-mvp/T4 --git-revision "$REV"
    for f in "$@"; do
        "$EVIDENCE" add-artifact "$m" "$f"
    done
    "$EVIDENCE" add-check "$m" boot "$exit_code" --command "true"
    "$EVIDENCE" finalize "$m"
}

@test "promotes all rpms to stable byte-identical and stores manifest + runs createrepo" {
    local repo="$BATS_TEST_TMPDIR/repo"
    make_candidate_set "$repo"
    local testing="$repo/26.04/x86_64/testing"
    local manifest="$BATS_TEST_TMPDIR/manifest.json"
    write_manifest "$manifest" test x86_64 0 "$testing/one.rpm" "$testing/two.rpm"

    run "$PROMOTE" --repo-root "$repo" --release 26.04 --arch x86_64 --manifest "$manifest"
    [ "$status" -eq 0 ]
    [[ "$output" == *"promoted 2, skipped 0"* ]]

    local stable="$repo/26.04/x86_64/stable"
    [ -f "$stable/one.rpm" ]
    [ -f "$stable/two.rpm" ]
    cmp -s "$testing/one.rpm" "$stable/one.rpm"
    cmp -s "$testing/two.rpm" "$stable/two.rpm"

    # Manifest stored under promotions keyed by its own sha256.
    local manifest_sha
    manifest_sha="$(sha256sum "$manifest" | awk '{print $1}')"
    [ -f "$stable/promotions/$manifest_sha.json" ]
    cmp -s "$manifest" "$stable/promotions/$manifest_sha.json"

    # createrepo stub called exactly once with --update and the stable dir.
    [ "$(wc -l < "$CREATEREPO_LOG")" -eq 2 ]
    grep -q -- '--update' "$CREATEREPO_LOG"
    grep -qF -- "$stable" "$CREATEREPO_LOG"
}

@test "missing --manifest flag is a usage error (exit 2)" {
    local repo="$BATS_TEST_TMPDIR/repo"
    make_candidate_set "$repo"
    run "$PROMOTE" --repo-root "$repo" --release 26.04 --arch x86_64
    [ "$status" -eq 2 ]
    [ ! -d "$repo/26.04/x86_64/stable" ]
}

@test "an unreadable manifest is refused (exit 1) and stable stays absent" {
    local repo="$BATS_TEST_TMPDIR/repo"
    make_candidate_set "$repo"
    run "$PROMOTE" --repo-root "$repo" --release 26.04 --arch x86_64 \
        --manifest "$BATS_TEST_TMPDIR/nope.json"
    [ "$status" -eq 1 ]
    [ ! -d "$repo/26.04/x86_64/stable" ]
}

@test "a fail manifest is refused" {
    local repo="$BATS_TEST_TMPDIR/repo"
    make_candidate_set "$repo"
    local testing="$repo/26.04/x86_64/testing"
    local manifest="$BATS_TEST_TMPDIR/manifest.json"
    write_manifest "$manifest" test x86_64 1 "$testing/one.rpm" "$testing/two.rpm"

    run "$PROMOTE" --repo-root "$repo" --release 26.04 --arch x86_64 --manifest "$manifest"
    [ "$status" -eq 1 ]
    [ ! -d "$repo/26.04/x86_64/stable" ]
}

@test "a candidate modified after the manifest is refused naming that file" {
    local repo="$BATS_TEST_TMPDIR/repo"
    make_candidate_set "$repo"
    local testing="$repo/26.04/x86_64/testing"
    local manifest="$BATS_TEST_TMPDIR/manifest.json"
    write_manifest "$manifest" test x86_64 0 "$testing/one.rpm" "$testing/two.rpm"
    printf 'tampered\n' >> "$testing/one.rpm"

    run "$PROMOTE" --repo-root "$repo" --release 26.04 --arch x86_64 --manifest "$manifest"
    [ "$status" -eq 1 ]
    [[ "$output" == *"one.rpm"* ]]
    [ ! -d "$repo/26.04/x86_64/stable" ]
}

@test "an extra untested rpm in testing is refused" {
    local repo="$BATS_TEST_TMPDIR/repo"
    make_candidate_set "$repo"
    local testing="$repo/26.04/x86_64/testing"
    printf 'three content\n' > "$testing/three.rpm"
    local manifest="$BATS_TEST_TMPDIR/manifest.json"
    write_manifest "$manifest" test x86_64 0 "$testing/one.rpm" "$testing/two.rpm"

    run "$PROMOTE" --repo-root "$repo" --release 26.04 --arch x86_64 --manifest "$manifest"
    [ "$status" -eq 1 ]
    [[ "$output" == *"three.rpm"* ]]
    [ ! -d "$repo/26.04/x86_64/stable" ]
}

@test "an extra rpm with identical bytes but a different name is refused" {
    local repo="$BATS_TEST_TMPDIR/repo"
    make_candidate_set "$repo"
    local testing="$repo/26.04/x86_64/testing"
    cp "$testing/one.rpm" "$testing/one-copy.rpm"
    local manifest="$BATS_TEST_TMPDIR/manifest.json"
    write_manifest "$manifest" test x86_64 0 "$testing/one.rpm" "$testing/two.rpm"

    run "$PROMOTE" --repo-root "$repo" --release 26.04 --arch x86_64 --manifest "$manifest"
    [ "$status" -eq 1 ]
    [[ "$output" == *"one-copy.rpm"* ]]
    [ ! -d "$repo/26.04/x86_64/stable" ]
}

@test "a manifest rpm missing from testing is refused" {
    local repo="$BATS_TEST_TMPDIR/repo"
    make_candidate_set "$repo"
    local testing="$repo/26.04/x86_64/testing"
    printf 'three content\n' > "$testing/three.rpm"
    local manifest="$BATS_TEST_TMPDIR/manifest.json"
    write_manifest "$manifest" test x86_64 0 \
        "$testing/one.rpm" "$testing/two.rpm" "$testing/three.rpm"
    rm "$testing/three.rpm"

    run "$PROMOTE" --repo-root "$repo" --release 26.04 --arch x86_64 --manifest "$manifest"
    [ "$status" -eq 1 ]
    [[ "$output" == *"three.rpm"* ]]
    [ ! -d "$repo/26.04/x86_64/stable" ]
}

@test "a build-kind manifest is refused" {
    local repo="$BATS_TEST_TMPDIR/repo"
    make_candidate_set "$repo"
    local testing="$repo/26.04/x86_64/testing"
    local manifest="$BATS_TEST_TMPDIR/manifest.json"
    write_manifest "$manifest" build x86_64 0 "$testing/one.rpm" "$testing/two.rpm"

    run "$PROMOTE" --repo-root "$repo" --release 26.04 --arch x86_64 --manifest "$manifest"
    [ "$status" -eq 1 ]
    [[ "$output" == *"kind"* ]]
    [ ! -d "$repo/26.04/x86_64/stable" ]
}

@test "a ship-kind manifest is refused" {
    local repo="$BATS_TEST_TMPDIR/repo"
    make_candidate_set "$repo"
    local testing="$repo/26.04/x86_64/testing"
    local manifest="$BATS_TEST_TMPDIR/manifest.json"
    write_manifest "$manifest" ship x86_64 0 "$testing/one.rpm" "$testing/two.rpm"

    run "$PROMOTE" --repo-root "$repo" --release 26.04 --arch x86_64 --manifest "$manifest"
    [ "$status" -eq 1 ]
    [[ "$output" == *"kind"* ]]
    [ ! -d "$repo/26.04/x86_64/stable" ]
}

@test "a manifest arch mismatch is refused" {
    local repo="$BATS_TEST_TMPDIR/repo"
    make_candidate_set "$repo"
    local testing="$repo/26.04/x86_64/testing"
    local manifest="$BATS_TEST_TMPDIR/manifest.json"
    write_manifest "$manifest" test i686 0 "$testing/one.rpm" "$testing/two.rpm"

    run "$PROMOTE" --repo-root "$repo" --release 26.04 --arch x86_64 --manifest "$manifest"
    [ "$status" -eq 1 ]
    [[ "$output" == *"arch"* ]]
    [ ! -d "$repo/26.04/x86_64/stable" ]
}

@test "stable with same-name different bytes is refused, stable unchanged" {
    local repo="$BATS_TEST_TMPDIR/repo"
    make_candidate_set "$repo"
    local testing="$repo/26.04/x86_64/testing"
    local stable="$repo/26.04/x86_64/stable"
    mkdir -p "$stable"
    printf 'different bytes\n' > "$stable/one.rpm"
    local manifest="$BATS_TEST_TMPDIR/manifest.json"
    write_manifest "$manifest" test x86_64 0 "$testing/one.rpm" "$testing/two.rpm"

    run "$PROMOTE" --repo-root "$repo" --release 26.04 --arch x86_64 --manifest "$manifest"
    [ "$status" -eq 1 ]
    [[ "$output" == *"one.rpm"* ]]
    [ "$(cat "$stable/one.rpm")" = "different bytes" ]
    [ ! -f "$stable/two.rpm" ]
}

@test "stable with same-name same bytes is skipped and promotion succeeds" {
    local repo="$BATS_TEST_TMPDIR/repo"
    make_candidate_set "$repo"
    local testing="$repo/26.04/x86_64/testing"
    local stable="$repo/26.04/x86_64/stable"
    mkdir -p "$stable"
    cp "$testing/one.rpm" "$stable/one.rpm"
    local manifest="$BATS_TEST_TMPDIR/manifest.json"
    write_manifest "$manifest" test x86_64 0 "$testing/one.rpm" "$testing/two.rpm"

    run "$PROMOTE" --repo-root "$repo" --release 26.04 --arch x86_64 --manifest "$manifest"
    [ "$status" -eq 0 ]
    [[ "$output" == *"promoted 1, skipped 1"* ]]
    [ -f "$stable/two.rpm" ]
    cmp -s "$testing/two.rpm" "$stable/two.rpm"
}

@test "a failing createrepo makes promote exit non-zero" {
    local repo="$BATS_TEST_TMPDIR/repo"
    make_candidate_set "$repo"
    local testing="$repo/26.04/x86_64/testing"
    local manifest="$BATS_TEST_TMPDIR/manifest.json"
    write_manifest "$manifest" test x86_64 0 "$testing/one.rpm" "$testing/two.rpm"

    local failstub="$BATS_TEST_TMPDIR/fail-createrepo"
    cat > "$failstub" <<'EOF'
#!/bin/sh
exit 1
EOF
    chmod +x "$failstub"

    MQL_CREATEREPO="$failstub" run "$PROMOTE" --repo-root "$repo" \
        --release 26.04 --arch x86_64 --manifest "$manifest"
    [ "$status" -ne 0 ]
}

@test "dry run changes nothing and does not call createrepo" {
    local repo="$BATS_TEST_TMPDIR/repo"
    make_candidate_set "$repo"
    local testing="$repo/26.04/x86_64/testing"
    local manifest="$BATS_TEST_TMPDIR/manifest.json"
    write_manifest "$manifest" test x86_64 0 "$testing/one.rpm" "$testing/two.rpm"

    run "$PROMOTE" --repo-root "$repo" --release 26.04 --arch x86_64 \
        --manifest "$manifest" --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"would promote"* ]]
    [ ! -d "$repo/26.04/x86_64/stable" ]
    [ ! -s "$CREATEREPO_LOG" ]
}

@test "bad --release or --arch values are usage errors (exit 2)" {
    local repo="$BATS_TEST_TMPDIR/repo"
    make_candidate_set "$repo"

    run "$PROMOTE" --repo-root "$repo" --release "26" --arch x86_64 --manifest m.json
    [ "$status" -eq 2 ]

    run "$PROMOTE" --repo-root "$repo" --release 26.04 --arch "x86_64!" --manifest m.json
    [ "$status" -eq 2 ]

    run "$PROMOTE" --repo-root "$repo" --release 26.04.1 --arch x86_64 --manifest m.json
    [ "$status" -eq 2 ]
}
