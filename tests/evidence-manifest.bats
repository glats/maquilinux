#!/usr/bin/env bats
# Tests for scripts/evidence-manifest.sh: JSON evidence manifest v1 writer,
# validator and verifier. These tests do not run builds, VMs or publication.

# Write the manifest that carries an mDNS host token.
#
# A tracked file must never carry that token: the EP-HOST lint (lib/lint.sh)
# forbids mDNS machine names in versioned files. The token is therefore
# assembled here from pieces and written into $BATS_TEST_TMPDIR, and the
# manifest is derived from the tracked valid.json fixture.
make_bad_host_fixture() {
    local out="$1"
    local label="example"
    local dot="."
    local host="${label}${dot}local"
    sed "s|\"command\": \"true\"|\"command\": \"rsync -a out/ ${host}:/srv\"|" \
        "$FIX/valid.json" > "$out"
    grep -qF "$host" "$out"
}

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$ROOT/scripts/evidence-manifest.sh"
    FIX="$ROOT/tests/fixtures/evidence"
    REV="0123456789abcdef0123456789abcdef01234567"
    export MQL_EVIDENCE_NOW="2026-11-11T19:00:00Z"
    BAD_HOST="$BATS_TEST_TMPDIR/bad-host.json"
    make_bad_host_fixture "$BAD_HOST"
}

@test "valid manifest passes validation" {
    run "$SCRIPT" validate "$FIX/valid.json"
    [ "$status" -eq 0 ]
}

@test "each invalid fixture is rejected with exit 1" {
    for f in "$FIX"/bad-*.json "$BAD_HOST"; do
        run "$SCRIPT" validate "$f"
        [ "$status" -eq 1 ] || {
            echo "expected exit 1 for $(basename "$f"), got $status" >&2
            return 1
        }
    done
}

@test "bad schema string is reported" {
    run "$SCRIPT" validate "$FIX/bad-schema.json"
    [ "$status" -eq 1 ]
    [[ "$output" == *"schema"* ]]
}

@test "unknown top-level key is reported" {
    run "$SCRIPT" validate "$FIX/bad-unknown-key.json"
    [ "$status" -eq 1 ]
    [[ "$output" == *"unknown top-level key"* ]]
}

@test "missing field is reported" {
    run "$SCRIPT" validate "$FIX/bad-missing-field.json"
    [ "$status" -eq 1 ]
    [[ "$output" == *"missing field"* ]]
}

@test "bad sha256 is reported" {
    run "$SCRIPT" validate "$FIX/bad-sha256.json"
    [ "$status" -eq 1 ]
    [[ "$output" == *"sha256"* ]]
}

@test "result pass with a non-zero check is reported" {
    run "$SCRIPT" validate "$FIX/bad-result-mismatch.json"
    [ "$status" -eq 1 ]
    [[ "$output" == *"result is pass"* ]]
}

@test "duplicate check id is reported" {
    run "$SCRIPT" validate "$FIX/bad-duplicate-check-id.json"
    [ "$status" -eq 1 ]
    [[ "$output" == *"duplicated"* ]]
}

@test "finished_at before started_at is reported" {
    run "$SCRIPT" validate "$FIX/bad-finished-before-started.json"
    [ "$status" -eq 1 ]
    [[ "$output" == *"before started_at"* ]]
}

@test "host-like mDNS value is reported without naming a machine" {
    run "$SCRIPT" validate "$BAD_HOST"
    [ "$status" -eq 1 ]
    [[ "$output" == *"mDNS"* ]]
}

@test "bad role is reported" {
    run "$SCRIPT" validate "$FIX/bad-role.json"
    [ "$status" -eq 1 ]
    [[ "$output" == *"role"* ]]
}

@test "writer round trip finalizes to a passing manifest" {
    cd "$BATS_TEST_TMPDIR"
    printf 'artifact content\n' > a.bin
    printf 'input content\n' > in.spec

    run "$SCRIPT" init m.json --kind test --stage R1 --role builder --arch x86_64 \
        --odd-task cli-mvp/T4 --git-revision "$REV"
    [ "$status" -eq 0 ]

    run "$SCRIPT" add-input m.json in.spec
    [ "$status" -eq 0 ]

    run "$SCRIPT" add-artifact m.json a.bin
    [ "$status" -eq 0 ]

    run "$SCRIPT" add-check m.json boot 0 --command "true"
    [ "$status" -eq 0 ]

    run "$SCRIPT" finalize m.json
    [ "$status" -eq 0 ]

    run "$SCRIPT" validate m.json
    [ "$status" -eq 0 ]

    grep -q '"result": "pass"' m.json
}

@test "a failing check finalizes to fail and verify exits 1" {
    cd "$BATS_TEST_TMPDIR"
    printf 'artifact content\n' > a.bin

    run "$SCRIPT" init m.json --kind test --stage R1 --role builder --arch x86_64 \
        --git-revision "$REV"
    run "$SCRIPT" add-artifact m.json a.bin
    run "$SCRIPT" add-check m.json boot 1 --command "false"
    run "$SCRIPT" finalize m.json
    [ "$status" -eq 0 ]

    grep -q '"result": "fail"' m.json

    run "$SCRIPT" verify m.json a.bin
    [ "$status" -eq 1 ]
}

@test "verify passes for the exact artifact bytes" {
    cd "$BATS_TEST_TMPDIR"
    cp "$FIX/valid.json" .
    cp "$FIX/artifact-a.bin" .

    run "$SCRIPT" verify valid.json artifact-a.bin
    [ "$status" -eq 0 ]
}

@test "verify fails after changing one byte of an artifact" {
    cd "$BATS_TEST_TMPDIR"
    cp "$FIX/valid.json" .
    cp "$FIX/artifact-a.bin" .
    printf 'x' >> artifact-a.bin

    run "$SCRIPT" verify valid.json artifact-a.bin
    [ "$status" -eq 1 ]
}

@test "verify fails for an unlisted file" {
    cd "$BATS_TEST_TMPDIR"
    cp "$FIX/valid.json" .
    printf 'not in the manifest\n' > other.bin

    run "$SCRIPT" verify valid.json other.bin
    [ "$status" -eq 1 ]
}

@test "verify fails for a fail manifest" {
    cd "$BATS_TEST_TMPDIR"
    printf 'artifact content\n' > a.bin
    run "$SCRIPT" init m.json --kind test --stage R1 --role builder --arch x86_64 \
        --git-revision "$REV"
    run "$SCRIPT" add-artifact m.json a.bin
    run "$SCRIPT" add-check m.json boot 1
    run "$SCRIPT" finalize m.json

    run "$SCRIPT" verify m.json a.bin
    [ "$status" -eq 1 ]
}

@test "usage errors exit 2" {
    run "$SCRIPT"
    [ "$status" -eq 2 ]

    run "$SCRIPT" bogus "$BATS_TEST_TMPDIR/x"
    [ "$status" -eq 2 ]

    run "$SCRIPT" validate
    [ "$status" -eq 2 ]

    run "$SCRIPT" init m.json --kind test --stage R1 --role builder
    [ "$status" -eq 2 ]
}

@test "validation failures exit 1" {
    run "$SCRIPT" validate "$FIX/bad-role.json"
    [ "$status" -eq 1 ]

    run "$SCRIPT" verify "$FIX/bad-role.json"
    [ "$status" -eq 1 ]
}
