#!/usr/bin/env bats
# Tests for the CA bundle packaging chain:
#   ca-certificates ships the Mozilla bundle, the relative OpenSSL default
#   link (/etc/ssl/cert.pem) and the /etc/pki/tls/certs compatibility links;
#   openssl builds with --openssldir=/etc/ssl, so /etc/ssl/cert.pem is the
#   default trust file;
#   curl is built with an explicit --with-ca-bundle and depends on
#   ca-certificates, so libcurl never falls back to a build-host guess;
#   the release package pulls ca-certificates into every image.
# Text-only and offline: no rpm is needed, a stub rpm serves the FHS lint.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    STUB="$BATS_TEST_TMPDIR/bin"
    FIX="$BATS_TEST_TMPDIR/rpms"
    mkdir -p "$STUB" "$FIX"
    cat > "$STUB/rpm" <<'EOF'
#!/usr/bin/env bash
# Stub: rpm -qp --qf '%{ARCH}' <f>  |  rpm -qlp <f>
f="${@: -1}"
case "$1" in
    -qp) cat "$f.arch" ;;
    -qlp) cat "$f.files" ;;
    *) exit 2 ;;
esac
EOF
    chmod +x "$STUB/rpm"
    export PATH="$STUB:$PATH"
}

# spec_files_paths <spec>
# Prints the paths listed in the %files section: owned directories plus files.
spec_files_paths() {
    awk '/^%files/ { inside = 1; next }
         inside && /^%changelog/ { exit }
         inside { print }' "$1" \
        | grep -oE '^(%dir[[:space:]]+)?/[^[:space:]]+' \
        | sed -E 's|^%dir[[:space:]]+||'
}

# assert_listed <path> <path>...
# Fails unless the first argument appears among the remaining ones.
assert_listed() {
    local needle="$1"
    shift
    local item
    for item in "$@"; do
        [ "$item" = "$needle" ] && return 0
    done
    echo "not listed: $needle" >&2
    return 1
}

@test "ca-certificates installs the CA bundle and the relative default link" {
    spec="$ROOT/packages/ca-certificates/ca-certificates.spec"
    run grep -qE 'install -vm 644 cacert\.pem %\{buildroot\}/etc/ssl/certs/ca-certificates\.crt' "$spec"
    [ "$status" -eq 0 ]
    # The default link must be relative so it stays valid under the /etc tree.
    run grep -qE 'ln -sv certs/ca-certificates\.crt %\{buildroot\}/etc/ssl/cert\.pem' "$spec"
    [ "$status" -eq 0 ]
    run grep -qE 'ln -sv /etc/ssl/certs/ca-certificates\.crt %\{buildroot\}/etc/ssl/cert\.pem' "$spec"
    [ "$status" -ne 0 ]
}

@test "ca-certificates creates both pki compatibility links" {
    spec="$ROOT/packages/ca-certificates/ca-certificates.spec"
    run grep -qE 'ln -sv /etc/ssl/certs/ca-certificates\.crt %\{buildroot\}/etc/pki/tls/certs/ca-bundle\.crt' "$spec"
    [ "$status" -eq 0 ]
    run grep -qE 'ln -sv /etc/ssl/certs/ca-certificates\.crt %\{buildroot\}/etc/pki/tls/certs/ca-bundle\.trust\.crt' "$spec"
    [ "$status" -eq 0 ]
}

@test "ca-certificates lists the bundle, the default link and both compat links in %files" {
    mapfile -t paths < <(spec_files_paths "$ROOT/packages/ca-certificates/ca-certificates.spec")
    [ "${#paths[@]}" -gt 0 ]
    for path in \
        /etc/ssl/certs/ca-certificates.crt \
        /etc/ssl/cert.pem \
        /etc/pki/tls/certs/ca-bundle.crt \
        /etc/pki/tls/certs/ca-bundle.trust.crt
    do
        assert_listed "$path" "${paths[@]}"
    done
}

@test "the ca-certificates source is present in package sources" {
    spec="$ROOT/packages/ca-certificates/ca-certificates.spec"
    source_url="$(sed -nE 's/^Source0:[[:space:]]*//p' "$spec" | head -1)"
    [ -n "$source_url" ]
    basename="${source_url##*/}"
    [ -n "$basename" ]
    [ -f "$ROOT/packages/ca-certificates/sources/$basename" ]
}

@test "openssl builds with /etc/ssl as its openssldir" {
    spec="$ROOT/packages/openssl/openssl.spec"
    run grep -qE -- '--openssldir=/etc/ssl([[:space:]]|$)' "$spec"
    [ "$status" -eq 0 ]
}

@test "curl is built with an explicit CA bundle and requires ca-certificates" {
    spec="$ROOT/packages/curl/curl.spec"
    run grep -qE -- '--with-ca-bundle=/etc/ssl/certs/ca-certificates\.crt' "$spec"
    [ "$status" -eq 0 ]
    run grep -qE '^Requires:[[:space:]]+ca-certificates[[:space:]]*$' "$spec"
    [ "$status" -eq 0 ]
}

@test "the release package requires ca-certificates" {
    spec="$ROOT/packages/maquilinux-release/maquilinux-release.spec"
    run grep -qE '^Requires:[[:space:]]+ca-certificates[[:space:]]*$' "$spec"
    [ "$status" -eq 0 ]
}

@test "the CA bundle file list passes the FHS lint" {
    mapfile -t paths < <(spec_files_paths "$ROOT/packages/ca-certificates/ca-certificates.spec")
    [ "${#paths[@]}" -eq 9 ]
    for path in \
        /etc/ssl \
        /etc/ssl/certs \
        /etc/pki \
        /etc/pki/tls \
        /etc/pki/tls/certs \
        /etc/ssl/certs/ca-certificates.crt \
        /etc/ssl/cert.pem \
        /etc/pki/tls/certs/ca-bundle.crt \
        /etc/pki/tls/certs/ca-bundle.trust.crt
    do
        assert_listed "$path" "${paths[@]}"
    done

    : > "$FIX/ca-certificates.rpm"
    printf '%s' "noarch" > "$FIX/ca-certificates.rpm.arch"
    printf '%s\n' "${paths[@]}" > "$FIX/ca-certificates.rpm.files"

    run "$ROOT/mql" lint fhs "$FIX/ca-certificates.rpm"
    [ "$status" -eq 0 ]
    [[ "$output" == *"0 violation"* ]]
}

@test "curl.spec passes the spec lint" {
    run "$ROOT/mql" lint spec "$ROOT/packages/curl/curl.spec"
    [ "$status" -eq 0 ]
    [[ "$output" == *"1 spec(s), 0 violation(s)"* ]]
}
