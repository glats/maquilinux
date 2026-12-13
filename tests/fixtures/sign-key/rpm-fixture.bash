build_fixture_rpm() {
    local top="$1"
    mkdir -p "$top"
    cat >"$top/fixture.spec" <<'EOF'
Name: seed-fixture
Version: 1
Release: 1
Summary: Verification fixture
License: MIT
BuildArch: noarch
%description
Verification fixture.
%install
mkdir -p %{buildroot}/usr/share
printf 'fixture payload\n' >%{buildroot}/usr/share/seed-fixture
%files
/usr/share/seed-fixture
EOF
    rpmbuild -bb --define "_topdir $top" --define '_binary_filedigest_algorithm 8' \
        --define '_build_id_links none' --define '__os_install_post %{nil}' "$top/fixture.spec" >&2
    printf '%s\n' "$top/RPMS/noarch/seed-fixture-1-1.noarch.rpm"
}

make_fixture_signer() {
    local home="$1" primary
    mkdir -m 700 "$home"
    GNUPGHOME="$home" gpg --batch --pinentry-mode loopback --passphrase '' \
        --quick-generate-key 'RPM Fixture <rpm@invalid>' rsa2048 cert never >&2
    primary=$(GNUPGHOME="$home" gpg --batch --with-colons --list-keys | awk -F: '$1=="fpr" {print $10; exit}')
    GNUPGHOME="$home" gpg --batch --pinentry-mode loopback --passphrase '' --quick-add-key "$primary" rsa2048 sign 1y >&2
    GNUPGHOME="$home" gpg --batch --with-colons --list-keys | awk -F: '$1=="sub" {subkey=1; next} $1=="fpr" && subkey {print $10; exit}'
}
