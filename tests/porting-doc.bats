#!/usr/bin/env bats
# Tests for docs/PORTING.md: the porting and fork-scope document.
#
# These are documentation checks, not a port. The document tells a fork what
# it may change (another init system, another CPU architecture), where the
# extension points live in the tree today, and what the team does not
# support. This file only verifies that the document exists, names its
# required sections in order, names the extension points it claims to
# document, cites only real repository paths, passes `mql lint docs`, and
# that the lint really bites on a fixture that cites a dead path.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    DOC="$ROOT/docs/PORTING.md"
    FIXTURE="$ROOT/tests/fixtures/porting-doc/dead-path.md"
}

# The required section headings, in the order the document must present.
REQUIRED_HEADINGS=(
    "## Official scope and fork scope"
    "## Architecture extension points"
    "## Init system extension points"
    "## Unsupported and out of scope"
    "## Known hard-coded values"
)

@test "the porting document exists" {
    [ -f "$DOC" ]
}

@test "the document has all required section headings in order" {
    local headings_line=1
    for heading in "${REQUIRED_HEADINGS[@]}"; do
        if ! grep -q "^${heading}$" "$DOC"; then
            echo "missing heading: $heading" >&2
            return 1
        fi
        # Preserve order: this heading must appear after the previous one.
        local pos
        pos="$(grep -n "^${heading}$" "$DOC" | head -1 | cut -d: -f1)"
        if [ "$pos" -lt "$headings_line" ]; then
            echo "heading out of order: $heading (line $pos)" >&2
            return 1
        fi
        headings_line="$pos"
    done
}

@test "the document names the architecture table and the service macros file" {
    grep -qF 'lib/arch.sh' "$DOC" || {
        echo "the document does not name lib/arch.sh"; return 1; }
    grep -qF 'packages/maquilinux-macros/sources/macros.maquilinux-service' "$DOC" || {
        echo "the document does not name the service macro source"; return 1; }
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
        lib/*|scripts/*|docs/*|agent_docs/*|.github/*|tests/*|packages/*|odd/*|images/*) return 0 ;;
        *) return 1 ;;
    esac
}

@test "every repository path the document cites in backticks exists" {
    [ -f "$DOC" ] || { echo "missing document: docs/PORTING.md"; return 1; }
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

@test "mql lint docs reports no violation for the document" {
    run "$ROOT/mql" lint docs "$DOC"
    [ "$status" -eq 0 ]
    [[ "$output" == *"0 violation(s)"* ]]
}

@test "the lint bites: a fixture citing a dead path fails lint docs" {
    [ -f "$FIXTURE" ] || {
        echo "missing fixture: tests/fixtures/porting-doc/dead-path.md"; return 1; }
    run "$ROOT/mql" lint docs "$FIXTURE"
    [ "$status" -eq 1 ]
    [[ "$output" == *"DOC-PATH"* ]]
}
