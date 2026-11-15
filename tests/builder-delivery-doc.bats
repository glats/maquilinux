#!/usr/bin/env bats
# Offline, text-only contract checks for the builder delivery proposal.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    DOC="$ROOT/docs/builder-delivery.md"
}

REQUIRED_HEADINGS=(
    "## Constraints"
    "## Delivery options"
    "## Per-role deployment"
    "## Promote and publish flow"
    "## Upgrade and rollback"
    "## Decisions for the human"
    "## Out of scope"
)

@test "the builder-delivery proposal document exists" {
    [ -f "$DOC" ]
}

@test "builder delivery has all seven exact headings in order" {
    local heading pos previous=0
    for heading in "${REQUIRED_HEADINGS[@]}"; do
        pos="$(grep -nxF "$heading" "$DOC" | head -1 | cut -d: -f1)"
        if [ -z "$pos" ] || [ "$pos" -le "$previous" ]; then
            echo "missing or out-of-order heading: $heading" >&2
            return 1
        fi
        previous="$pos"
    done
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

@test "every backticked builder delivery repository path exists" {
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

@test "builder delivery names the roles and public destinations" {
    local token
    for token in builder signer publisher repo.maquilinux.org download.maquilinux.org; do
        grep -qwF "$token" "$DOC"
    done
}

@test "builder delivery compares all three delivery options" {
    local section option
    section="$(sed -n '/^## Delivery options$/,/^## Per-role deployment$/p' "$DOC")"
    for option in '(a)' '(b)' '(c)'; do
        grep -qF "$option" <<<"$section"
    done
    grep -q 'go build' <<<"$section"
    grep -q 'CGO_ENABLED=0' <<<"$section"
    grep -q 'maquilinux-builder' <<<"$section"
    grep -q 'golang' <<<"$section"
}

@test "builder delivery has at least five numbered human decisions" {
    local section n
    section="$(sed -n '/^## Decisions for the human$/,/^## Out of scope$/p' "$DOC")"
    n="$(printf '%s\n' "$section" | grep -cE '^[0-9]+\.')"
    [ "$n" -ge 5 ]
}

@test "builder delivery records the completed signing amendment without fingerprints" {
    grep -q '2026-11-14 amendment' "$DOC"
    grep -q 'strip-primary is complete' "$DOC"
    grep -q 'release signing subkey' "$DOC"
    ! grep -qE '[[:xdigit:]]{40}' "$DOC"
}

@test "the builder delivery proposal commit changes no implementation paths" {
    # Inspect the introducing commit, not unrelated future branches.
    local intro changed
    intro="$(git -C "$ROOT" log --format=%H --diff-filter=A -- docs/builder-delivery.md 2>/dev/null | tail -1)"
    if [ -z "$intro" ]; then
        skip "the commit that added the proposal is unknown"
    fi
    changed="$(git -C "$ROOT" diff --name-only "${intro}^" "$intro" -- .github/ scripts/ lib/ SPECS/ mql)"
    if [ -n "$changed" ]; then
        echo "changed implementation paths: $changed" >&2
        return 1
    fi
}
