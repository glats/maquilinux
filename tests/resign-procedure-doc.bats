#!/usr/bin/env bats
# Offline, text-only checks for docs/resign-procedure.md; never use real keys.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    DOC="$ROOT/docs/resign-procedure.md"
    SUBKEY=BB48C18B6EC88389933F17A2EE26817981F8024A
}

REQUIRED_HEADINGS=(
    "## Scope"
    "## Prerequisites"
    "## Procedure"
    "## Effect on existing installs"
    "## Rollback"
    "## Evidence manifests and promotion"
)

STEP_HEADINGS=(
    "### 1. Confirm the signing keyring"
    "### 2. Audit the repository before"
    "### 3. Back up the channel"
    "### 4. Dry run"
    "### 5. Re-sign testing, then stable"
    "### 6. Verify against the new fingerprint"
    "### 7. Refresh the repository metadata"
    "### 8. Publish the release package and the public key last"
)

step_body() {
    awk -v n="$1" '
        /^### / { inside = ($2 == n ".") ; next }
        /^## / { inside = 0 }
        inside { print }
    ' "$DOC"
}

@test "the re-signing procedure document exists" {
    [ -f "$DOC" ]
}

@test "the document has the required second-level headings in order" {
    local expected actual
    expected="$(printf '%s\n' "${REQUIRED_HEADINGS[@]}")"
    actual="$(grep '^## ' "$DOC")"
    [ "$actual" = "$expected" ]
}

@test "the eight steps appear as numbered headings in the required order" {
    local expected actual
    expected="$(printf '%s\n' "${STEP_HEADINGS[@]}")"
    actual="$(grep '^### ' "$DOC")"
    [ "$actual" = "$expected" ]
}

@test "each step runs its command: key status, audit, dry run, re-sign, expect, createrepo, publish" {
    step_body 1 | grep -qF 'scripts/release-key-ceremony.sh status'
    step_body 1 | grep -qF 'strip-primary'
    step_body 2 | grep -qF 'scripts/verify-repo-signatures.sh'
    step_body 4 | grep -qF 'scripts/batch-sign-rpms.sh --dry-run --channel testing'
    step_body 4 | grep -qF -- '--channel stable'
    step_body 5 | grep -qF 'scripts/batch-sign-rpms.sh --channel testing'
    step_body 5 | grep -qF 'scripts/batch-sign-rpms.sh --channel stable'
    step_body 6 | grep -qF -- "--expect $SUBKEY"
    step_body 7 | grep -qF 'createrepo_c --update'
    step_body 8 | grep -qF 'packages/maquilinux-release/sources/RPM-GPG-KEY-maquilinux'
}

@test "testing is re-signed before stable and the public key is published after the metadata refresh" {
    local body testing stable
    body="$(step_body 5)"
    testing="$(grep -n -- '--channel testing' <<<"$body" | head -n 1 | cut -d: -f1)"
    stable="$(grep -n -- '--channel stable' <<<"$body" | head -n 1 | cut -d: -f1)"
    [ "$testing" -lt "$stable" ]
    [ "$(grep -n '^### 7\.' "$DOC" | cut -d: -f1)" -lt "$(grep -n '^### 8\.' "$DOC" | cut -d: -f1)" ]
    step_body 8 | grep -qF 'The reverse order would publish a key that does not verify'
}

@test "every step records its evidence" {
    local n
    for n in 1 2 3 4 5 6 7 8; do
        step_body "$n" | grep -q 'Evidence:' || { echo "step $n has no evidence"; return 1; }
    done
}

@test "the document records rollback and the open manifest decision" {
    local flat
    flat="$(tr '\n' ' ' <"$DOC" | tr -s ' ')"
    [[ "$flat" == *'restore the affected channel from the backup of step 3'* ]]
    [[ "$flat" == *'does not revoke any key'* ]]
    grep -qF '(a) Re-qualify after re-signing' "$DOC"
    grep -qF '(b) Extend the manifest' "$DOC"
    grep -qF '(c) Re-sign only before the first promotion' "$DOC"
}

@test "the document uses the signing-policy subkey fingerprint and keeps the passphrase with the user" {
    grep -qF "$SUBKEY" "$DOC"
    grep -qF "$SUBKEY" "$ROOT/docs/signing-policy.md"
    grep -qF 'The passphrase is typed in pinentry' "$DOC"
    grep -qF 'No agent, CI job or script may create, unlock or export release key material unattended' "$ROOT/docs/signing-policy.md"
    ! grep -qiE 'passphrase[[:space:]]*[=:][[:space:]]*[^[:space:]]' "$DOC"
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
