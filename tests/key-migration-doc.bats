#!/usr/bin/env bats
# Offline, text-only checks for docs/key-migration.md; never use real keys.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    DOC="$ROOT/docs/key-migration.md"
    POLICY="$ROOT/docs/signing-policy.md"
}

REQUIRED_HEADINGS=(
    "## Who this is for"
    "## The keys"
    "## Existing installs"
    "## Fresh installs and images"
    "## Retiring the legacy keys"
    "## Open decisions"
)

@test "the key migration document exists" {
    [ -f "$DOC" ]
}

@test "the document has exactly the required headings in order" {
    local expected actual
    expected="$(printf '%s\n' "${REQUIRED_HEADINGS[@]}")"
    actual="$(grep '^## ' "$DOC")"
    [ "$actual" = "$expected" ]
}

@test "every 40-hex fingerprint is a full fingerprint recorded in the signing policy" {
    local fpr count=0
    while IFS= read -r fpr; do
        [[ "$fpr" =~ ^[0-9A-F]{40}$ ]]
        grep -qF "$fpr" "$POLICY"
        count=$((count + 1))
    done < <(grep -oE '\b[0-9A-Fa-f]{40}\b' "$DOC" | sort -u)
    [ "$count" -eq 2 ]
}

@test "legacy keys are named by their 16-hex key IDs recorded in the policy" {
    local id
    for id in D8B34636E6A25C8C F2008A80753F302A; do
        grep -qF "$id" "$DOC"
        grep -qF "$id" "$POLICY"
    done
}

@test "the document gives the manual import after the fingerprint check and the upgrade path" {
    grep -qF 'gpg --show-keys --with-fingerprint RPM-GPG-KEY-maquilinux' "$DOC"
    grep -qF 'rpm --import RPM-GPG-KEY-maquilinux' "$DOC"
    grep -qF 'dnf upgrade maquilinux-release' "$DOC"
    [ "$(grep -n 'gpg --show-keys' "$DOC" | head -n 1 | cut -d: -f1)" -lt "$(grep -n 'rpm --import' "$DOC" | head -n 1 | cut -d: -f1)" ]
}

@test "the retirement and bridge-signing decisions stay open and revocation is not authorized" {
    grep -qF '**OPEN:** whether the one release package' "$DOC"
    grep -qF '**OPEN:** when to retire and revoke the legacy keys' "$DOC"
    grep -qF 'keeping the keys now does not authorize revoking them' "$DOC"
}

@test "the key files the document names are the ones the repo file lists" {
    local url release="$ROOT/packages/maquilinux-release" keys
    keys="$(grep -oE 'file:///etc/pki/rpm-gpg/[A-Za-z0-9._-]+' "$release/sources/maquilinux.repo")"
    while IFS= read -r url; do
        [ -f "$release/sources/${url##*/}" ]
        grep -qF "${url##*/}" "$release/maquilinux-release.spec"
    done <<< "$keys"
}

is_repo_path() {
    local token="${1%% *}"
    case "$token" in
        *[\*\?\[\]\<\>\$\{\}]*) return 1 ;;
    esac
    case "$token" in
        mql|mql.conf|lib/*|scripts/*|docs/*|agent_docs/*|.github/*|tests/*|packages/*|odd/*) return 0 ;;
        *) return 1 ;;
    esac
}

@test "every backticked repository path in the document exists" {
    local token missing=0
    while IFS= read -r token; do
        is_repo_path "$token" || continue
        token="${token%% *}"
        if [ ! -e "$ROOT/$token" ]; then
            echo "cited but missing: $token" >&2
            missing=1
        fi
    done < <(grep -oE '`[^`]+`' "$DOC" | sed -e 's/^`//' -e 's/`$//')
    [ "$missing" -eq 0 ]
}
