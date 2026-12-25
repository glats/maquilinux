#!/usr/bin/env bats
# Tests for docs/go-builder.md: the Go builder proposal document.
#
# These are documentation checks, not Go code. The document proposes a Go
# rewrite of the growing bash builder and now describes the initial Go
# implementation. This file verifies that the document exists, names its ten
# required sections in order, cites real repository paths, marks remaining
# proposed cmd/ and internal/ paths as proposed, lists at least six numbered
# decisions for the human, and describes the Go code that now exists.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    DOC="$ROOT/docs/go-builder.md"
}

# The ten required section headings, in the order the document must present.
REQUIRED_HEADINGS=(
    "## Goals and non-goals"
    "## Module layout"
    "## Build rules"
    "## CI-neutral contract"
    "## External command boundary"
    "## Port order"
    "## Coexistence with bash mql"
    "## Verification through the gate"
    "## Decisions for the human"
    "## Out of scope"
)

@test "the go-builder proposal document exists" {
    [ -f "$DOC" ]
}

@test "the document has all ten required section headings in order" {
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
# path this test must verify exists. Proposed paths under cmd/ and internal/
# are exempt (they do not exist yet), as are globs and <placeholders>.
is_repo_path() {
    local token="$1"
    case "$token" in
        cmd/*|internal/*) return 1 ;;
        *[\*\?\[\]\<\>\$\{\}]*) return 1 ;;
    esac
    case "$token" in
        mql|mql.conf) return 0 ;;
        lib/*|scripts/*|docs/*|agent_docs/*|.github/*|tests/*|SPECS/*|SOURCES/*|odd/*|openspec/*|sdd/*|specs/*|iso/*|images/*|tools/*) return 0 ;;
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

@test "proposed cmd/ and internal/ paths are marked as proposed" {
    local line token bad=0
    while IFS= read -r line; do
        printf '%s\n' "$line" | grep -qE '`(cmd|internal)/' || continue
        printf '%s\n' "$line" | grep -qi 'propos' && continue
        while IFS= read -r token; do
            case "$token" in
                cmd/*|internal/*)
                    if [ ! -e "$ROOT/$token" ]; then
                        echo "proposed path not marked: $line" >&2
                        bad=1
                        break
                    fi
                    ;;
            esac
        done < <(printf '%s\n' "$line" | grep -oE '`[^`]+`' | sed -e 's/^`//' -e 's/`$//')
    done < "$DOC"
    [ "$bad" -eq 0 ]
}

@test "the decisions section lists at least six numbered items" {
    local section n
    section="$(sed -n '/^## Decisions for the human/,/^## /p' "$DOC")"
    n="$(printf '%s\n' "$section" | grep -cE '^[0-9]+\.')"
    [ "$n" -ge 6 ]
}

@test "the repository contains Go code and the document describes it" {
    [ -f "$ROOT/go.mod" ]
    [ -f "$ROOT/cmd/maqui-build/main.go" ]
    grep -qF '`internal/specinventory`' "$DOC"
    grep -qF '`internal/specgraph`' "$DOC"
    grep -qF '`internal/pkgfs`' "$DOC"
    grep -qF '`cmd/maqui-build`' "$DOC"
}
