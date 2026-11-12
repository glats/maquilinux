#!/usr/bin/env bats
# Tests for docs/runner-model.md: the runner model proposal document.
#
# These are documentation checks, not a build or a runner. The document
# proposes how the builder, signer, publisher and qualifier roles run, with
# which privileges and on which hosts; this file only verifies that the
# document exists, names its seven required sections in order, cites only
# real repository paths, names the privileges every build step needs, lists at
# least six numbered decisions for the human, and that the commit making this
# proposal changes no file under .github/, scripts/ or lib/.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    DOC="$ROOT/docs/runner-model.md"
}

# The seven required section headings, in the order the document must present.
REQUIRED_HEADINGS=(
    "## Constraints"
    "## Runner options"
    "## Privileges per step"
    "## Privilege options"
    "## Separation of roles"
    "## Decisions for the human"
    "## Out of scope"
)

@test "the runner-model proposal document exists" {
    [ -f "$DOC" ]
}

@test "the document has all seven required section headings in order" {
    local headings_line=1
    for heading in "${REQUIRED_HEADINGS[@]}"; do
        if ! grep -qF "$heading" "$DOC"; then
            echo "missing heading: $heading" >&2
            return 1
        fi
        # Preserve order: this heading must appear after the previous one.
        local pos
        pos="$(grep -nF "$heading" "$DOC" | head -1 | cut -d: -f1)"
        if [ "$pos" -lt "$headings_line" ]; then
            echo "heading out of order: $heading (line $pos)" >&2
            return 1
        fi
        headings_line="$pos"
    done
}

# is_repo_path <token> -- exit 0 when a backticked token names a repository
# path this test must verify exists. Globs and <placeholders> are exempt.
is_repo_path() {
    local token="$1"
    case "$token" in
        *[\*\?\[\]\<\>\$\{\}]*) return 1 ;;
    esac
    case "$token" in
        mql|mql.conf) return 0 ;;
        lib/*|scripts/*|docs/*|agent_docs/*|.github/*|tests/*|SPECS/*|SOURCES/*|odd/*|openspec/*) return 0 ;;
        *) return 1 ;;
    esac
}

@test "every repository path the document cites in backticks exists" {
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

@test "the privileges section names CAP_SYS_ADMIN, /dev/kvm and the signer role" {
    local section
    section="$(sed -n '/^## Privileges per step/,/^## /p' "$DOC")"
    grep -q 'CAP_SYS_ADMIN' <<<"$section"
    grep -q '/dev/kvm' <<<"$section"
    grep -q 'signer' <<<"$section"
}

@test "the decisions section lists at least six numbered items" {
    local section n
    section="$(sed -n '/^## Decisions for the human/,/^## /p' "$DOC")"
    n="$(printf '%s\n' "$section" | grep -cE '^[0-9]+\.')"
    [ "$n" -ge 6 ]
}

@test "the proposal changes no file under .github/, scripts/ or lib/" {
    # The check belongs to the proposal itself, not to the branch that
    # happens to be checked out: the commit that added the document must
    # not have touched the CI, the scripts or the libraries. A later
    # branch may change them for its own bead.
    local intro
    intro="$(git -C "$ROOT" log --format=%H --diff-filter=A -- docs/runner-model.md 2>/dev/null | tail -1)"
    if [ -z "$intro" ]; then
        skip "the commit that added the proposal is unknown; cannot verify no protected-path changes"
    fi
    local changed
    changed="$(git -C "$ROOT" diff --name-only "${intro}^" "$intro" -- .github/ scripts/ lib/ 2>/dev/null || true)"
    if [ -n "$changed" ]; then
        echo "changed protected paths:" >&2
        echo "$changed" >&2
        return 1
    fi
}
