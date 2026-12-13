#!/usr/bin/env bats
# maquilinux-release ships the release key and both legacy public keys, lists
# them all in the .repo file and imports each one without swallowing errors.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SPEC="$ROOT/SPECS/maquilinux-release.spec"
    REPO="$ROOT/SOURCES/maquilinux.repo"
    KEYDIR=/etc/pki/rpm-gpg
    KEYS=(
        RPM-GPG-KEY-maquilinux
        RPM-GPG-KEY-maquilinux-2026-06-legacy
        RPM-GPG-KEY-maquilinux-security-legacy
    )
}

section() {
    awk -v name="$1" '
        $0 == "%" name { inside = 1; next }
        /^%(description|prep|build|install|check|pre|post|preun|postun|files|changelog)([[:space:]]|$)/ { inside = 0 }
        inside { print }
    ' "$SPEC"
}

gpgkey_urls() {
    awk '
        /^gpgkey=/ { inside = 1; sub(/^gpgkey=/, ""); for (i = 1; i <= NF; i++) print $i; next }
        inside && /^[[:space:]]/ { for (i = 1; i <= NF; i++) print $i; next }
        { inside = 0 }
    ' "$REPO"
}

spec_key_sources() {
    sed -n 's/^Source\([0-9]\+\):[[:space:]]\+\(RPM-GPG-KEY-[^[:space:]]*\)$/\1 \2/p' "$SPEC"
}

@test "gpgkey lists the release key first, then both legacy keys" {
    mapfile -t urls < <(gpgkey_urls)
    expected=()
    for key in "${KEYS[@]}"; do expected+=("file://$KEYDIR/$key"); done
    [ "${urls[*]}" = "${expected[*]}" ]
}

@test "every gpgkey path is a file the spec installs and lists in %files" {
    local url path name src install files
    install="$(section install)"
    files="$(section files)"
    while IFS= read -r url; do
        path="${url#file://}"
        name="$(basename "$path")"
        grep -qxF "$path" <<<"$files" || { echo "not in %files: $path"; return 1; }
        src="$(spec_key_sources | awk -v n="$name" '$2 == n { print $1 }')"
        [ -n "$src" ] || { echo "no Source for $name"; return 1; }
        grep -qxF "install -Dm644 %{SOURCE$src} %{buildroot}$path" <<<"$install" || { echo "not installed: $path"; return 1; }
    done < <(gpgkey_urls)
}

@test "the spec ships exactly the keys the repo file lists" {
    local listed sourced
    listed="$(gpgkey_urls | sed 's#^file://##' | sort)"
    sourced="$(spec_key_sources | awk -v d="$KEYDIR" '{ print d "/" $2 }' | sort)"
    [ "$listed" = "$sourced" ]
    [ "$(section files | grep -c "^$KEYDIR/RPM-GPG-KEY-")" -eq "${#KEYS[@]}" ]
}

@test "every key Source file exists in SOURCES and is a PGP public key block" {
    local num name missing=()
    while read -r num name; do
        [ -f "$ROOT/SOURCES/$name" ] || missing+=("$name")
    done < <(spec_key_sources)
    if [ "${#missing[@]}" -gt 0 ]; then
        echo "missing public key files: ${missing[*]}" >&2
        return 1
    fi
    while read -r num name; do
        [ "$(head -n 1 "$ROOT/SOURCES/$name")" = "-----BEGIN PGP PUBLIC KEY BLOCK-----" ]
        ! grep -q 'PRIVATE KEY' "$ROOT/SOURCES/$name"
    done < <(spec_key_sources)
}

@test "the key files carry the recorded fingerprints where gpg is available" {
    command -v gpg >/dev/null || skip "gpg not available"
    export GNUPGHOME="$BATS_TEST_TMPDIR/gnupg"
    mkdir -m 700 "$GNUPGHOME"
    key_info() { gpg --batch --show-keys --with-colons --with-subkey-fingerprint "$ROOT/SOURCES/$1"; }
    primary() { awk -F: '$1=="pub" {primary=1} $1=="fpr" && primary {print $10; primary=0} $1 ~ /^(sec|ssb)$/ {exit 1}'; }
    local release june security
    release=$(key_info "${KEYS[0]}")
    june=$(key_info "${KEYS[1]}")
    security=$(key_info "${KEYS[2]}")
    [ "$(primary <<<"$release")" = 6CB659CAC733F22436B81DB25C5012D739130755 ]
    [ "$(primary <<<"$june")" = 397EEB9BB0A309038A4B3BC7D8B34636E6A25C8C ]
    [ "$(primary <<<"$security")" = CC460A13897B7FD30BC8960DF2008A80753F302A ]
    awk -F: '$1=="sub" {subkey=1} $1=="fpr" && subkey {print $10; subkey=0}' <<<"$release" |
        grep -qx BB48C18B6EC88389933F17A2EE26817981F8024A
}

@test "%post imports each key and swallows no error" {
    local post key
    post="$(section post)"
    for key in "${KEYS[@]}"; do
        grep -qxF "rpm --import $KEYDIR/$key" <<<"$post" || { echo "no import of $key"; return 1; }
    done
    ! grep -E 'rpm --import.*(\|\||2>/dev/null)' <<<"$post"
}

@test "the release is bumped to 6.m264 with a changelog entry naming the keys" {
    local release entry
    release="$(sed -n 's/^Release:[[:space:]]*\([0-9]\+\)\.m264%{?dist}$/\1/p' "$SPEC")"
    [ "$release" -ge 6 ]
    entry="$(awk '/^%changelog$/ { inside = 1; next } inside && /^\* / { print_entry = ($0 ~ /26\.4-6\.m264/) } inside && print_entry { print }' "$SPEC")"
    [[ "$entry" == *'26.4-6.m264'* ]]
    [[ "$entry" == *'D8B34636E6A25C8C'* && "$entry" == *'F2008A80753F302A'* ]]
    [[ "$entry" == *'6CB659CAC733F22436B81DB25C5012D739130755'* ]]
}
