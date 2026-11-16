#!/usr/bin/env bats
# Offline, text-only checks for the release signing policy; never use real keys.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    DOC="$ROOT/docs/signing-policy.md"
}

REQUIRED_HEADINGS=(
    "## Scope"
    "## Keys and fingerprints"
    "## Custody"
    "## Fingerprint publication"
    "## Rotation"
    "## Revocation"
    "## Legacy keys"
    "## Re-signing order"
    "## Open decisions"
)

@test "the signing policy document exists" {
    [ -f "$DOC" ]
}

@test "signing policy has exactly the nine required headings in order" {
    [ -f "$DOC" ]
    local expected actual
    expected="$(printf '%s\n' "${REQUIRED_HEADINGS[@]}")"
    actual="$(grep '^## ' "$DOC")"
    [ "$actual" = "$expected" ]
}

@test "signing policy records full release fingerprints, expiry and legacy keys" {
    local token
    for token in \
        6CB659CAC733F22436B81DB25C5012D739130755 \
        BB48C18B6EC88389933F17A2EE26817981F8024A \
        2028-11-13 D8B34636E6A25C8C F2008A80753F302A; do
        grep -qF "$token" "$DOC"
    done
}

@test "signing policy mentions only approved key IDs and fingerprints" {
    local token
    while IFS= read -r token; do
        case "$token" in
            6CB659CAC733F22436B81DB25C5012D739130755|\
            BB48C18B6EC88389933F17A2EE26817981F8024A|\
            D8B34636E6A25C8C|F2008A80753F302A) ;;
            *) return 1 ;;
        esac
    done < <(grep -oE '\b[0-9A-F]{16,40}\b' "$DOC")
}

@test "signing policy requires the expiry reminder and six-month rotation" {
    grep -qF '210' "$DOC"
    grep -qF '6 months before expiry' "$DOC"
    grep -qF '2028-05' "$DOC"
    grep -qF 'repository signature verifier' "$DOC"
}

@test "signing policy separates custody and forbids automated key or passphrase handling" {
    grep -qF 'GNUPGHOME=~/.gnupg-maqui-release' "$DOC"
    grep -qF 'No agent, CI job or script ever creates, unlocks, exports or uses key material' "$DOC"
    grep -qF 'or handles the passphrase.' "$DOC"
}

# Globs and proposed <placeholders> are not literal repository paths.
is_repo_path() {
    local token="$1"
    case "$token" in
        *[\*\?\[\]\<\>\$\{\}]*) return 1 ;;
    esac
    case "$token" in
        mql|mql.conf|lib/*|scripts/*|docs/*|agent_docs/*|.github/*|tests/*|SPECS/*|SOURCES/*|odd/*) return 0 ;;
        *) return 1 ;;
    esac
}

@test "every backticked signing policy repository path exists" {
    [ -f "$DOC" ]
    local token missing=0
    while IFS= read -r token; do
        is_repo_path "$token" || continue
        if [ ! -e "$ROOT/$token" ]; then
            echo "cited but missing: $token" >&2
            missing=1
        fi
    done < <(grep -oE '`[^`]+`' "$DOC" | sed -e 's/^`//' -e 's/`$//')
    [ "$missing" -eq 0 ]
}

@test "repository tracked files contain no PGP private key block" {
    # Assemble the marker so this test does not match its own source.
    local marker='BEGIN PGP PRIVATE' file result found=0
    marker+=' KEY BLOCK'
    while IFS= read -r -d '' file; do
        [ -f "$ROOT/$file" ] || continue
        if grep -qF -- "$marker" "$ROOT/$file"; then
            echo "private key marker in: $file" >&2
            found=1
        else
            result=$?
            [ "$result" -eq 1 ] || return "$result"
        fi
    done < <(git -C "$ROOT" ls-files -z)
    [ "$found" -eq 0 ]
}
