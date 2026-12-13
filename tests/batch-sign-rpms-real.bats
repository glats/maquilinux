#!/usr/bin/env bats
# End-to-end signing with real gpg, rpmsign and rsync, using a throwaway key
# generated inside a temporary GNUPGHOME. Skipped where those tools are absent.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    W="$BATS_TEST_TMPDIR"
    for tool in gpg gpgconf rpmsign rpmbuild rpm rpmkeys rsync; do
        command -v "$tool" >/dev/null || skip "$tool not available"
    done
    export HOME="$W/home" GNUPGHOME="$W/gnupg"
    mkdir -p "$HOME"
    mkdir -m 700 "$GNUPGHOME"
}

teardown() {
    gpgconf --kill gpg-agent 2>/dev/null || true
}

gpgq() {
    gpg --batch --pinentry-mode loopback --passphrase '' "$@"
}

build_rpm() {
    mkdir -p "$W/rpmbuild/SPECS" "$W/repo/26.4/x86_64/stable"
    cat >"$W/rpmbuild/SPECS/fixture.spec" <<'EOF'
Name: fixture
Version: 1
Release: 1
Summary: fixture
License: MIT
BuildArch: noarch
%description
fixture
%files
EOF
    rpmbuild -bb --define "_topdir $W/rpmbuild" --define "_rpmdir $W/repo/26.4/x86_64/stable" \
        --define '_rpmfilename %{NAME}-%{VERSION}-%{RELEASE}.rpm' "$W/rpmbuild/SPECS/fixture.spec" >/dev/null 2>&1
}

@test "the named subkey signs and replaces the signature of a sibling subkey" {
    gpgq --quick-gen-key 'Fixture Real <real@example.invalid>' rsa2048 cert never 2>/dev/null
    primary="$(gpg --list-keys --with-colons | awk -F: '/^fpr/ { print $10; exit }')"
    gpgq --quick-add-key "$primary" rsa2048 sign never 2>/dev/null
    gpgq --quick-add-key "$primary" rsa2048 sign never 2>/dev/null
    mapfile -t subs < <(gpg --list-keys --with-colons | awk -F: '/^sub/ { s = 1; next } /^fpr/ && s { print $10; s = 0 }')
    [ "${#subs[@]}" -eq 2 ]
    target="${subs[0]}"

    build_rpm
    rpmsign --define "_gpg_name ${subs[1]}!" --resign "$W/repo/26.4/x86_64/stable/fixture-1-1.rpm" 2>/dev/null
    run "$ROOT/scripts/verify-repo-signatures.sh" --expect "$target" "$W/repo"
    [ "$status" -eq 1 ]

    run env MQL_PROJECT_ROOT="$W/cfg" MQL_SIGN_FINGERPRINT="$target" MQL_SIGN_REPO="$W/repo/26.4" \
        MQL_SIGN_STAGING="$W/staging" "$ROOT/scripts/batch-sign-rpms.sh"
    [ "$status" -eq 0 ]

    run "$ROOT/scripts/verify-repo-signatures.sh" --expect "$target" "$W/repo"
    [ "$status" -eq 0 ]
    [[ "$output" == *"${target: -16}"* ]]
}
