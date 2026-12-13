#!/usr/bin/env bats

setup() {
    for tool in gpg rpmbuild rpmsign rpmkeys rsync; do
        command -v "$tool" >/dev/null || skip "$tool unavailable"
    done
    ROOT="$BATS_TEST_DIRNAME/.."
    source "$ROOT/tests/fixtures/sign-key/rpm-fixture.bash"
    export HOME="$BATS_TEST_TMPDIR"
    export GNUPGHOME="$HOME/signer"
}

teardown() {
    [[ ! -d "${GNUPGHOME:-}" ]] || gpgconf --kill gpg-agent
}

@test "unattended batch signing produces a cryptographically trusted RPM" {
    fpr=$(make_fixture_signer "$GNUPGHOME")
    gpg --batch --armor --export "$fpr" >"$HOME/signer.asc"
    gpgconf --kill gpg-agent
    fixture=$(build_fixture_rpm "$HOME/build")
    repo="$HOME/repo"
    mkdir -p "$repo/noarch/testing" "$HOME/cfg" "$HOME/rpmroot"
    cp "$fixture" "$repo/noarch/testing/"
    run env MQL_PROJECT_ROOT="$HOME/cfg" MQL_SIGN_FINGERPRINT="$fpr" MQL_SIGN_REPO="$repo" \
        MQL_SIGN_GNUPGHOME="$GNUPGHOME" MQL_SIGN_UNATTENDED=1 "$ROOT/scripts/batch-sign-rpms.sh" --channel testing noarch
    [ "$status" -eq 0 ]
    rpmkeys --root "$HOME/rpmroot" --import "$HOME/signer.asc"
    run env LC_ALL=C rpmkeys --root "$HOME/rpmroot" -Kv "$repo/noarch/testing/${fixture##*/}"
    [ "$status" -eq 0 ]
    [[ "${output,,}" =~ signature[^[:cntrl:]]*:[[:space:]]ok ]]
}
