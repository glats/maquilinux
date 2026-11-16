#!/usr/bin/env bats
# Offline, text-only contract checks for the release policy.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    DOC="$ROOT/docs/release-policy.md"
}

REQUIRED_HEADINGS=(
    "## Scope"
    "## Source text"
    "## Cadence and version names"
    "## Support window"
    "## Security response"
    "## End of life"
    "## Conflicts with Distro.md"
    "## Open decisions"
)

@test "the release policy document exists" {
    [ -f "$DOC" ]
}

@test "release policy has exactly the eight required headings in order" {
    [ -f "$DOC" ]
    local expected actual
    expected="$(printf '%s\n' "${REQUIRED_HEADINGS[@]}")"
    actual="$(grep '^## ' "$DOC")"
    [ "$actual" = "$expected" ]
}

@test "release policy quotes the three support sentences verbatim from Distro.md" {
    [ -f "$DOC" ]
    local section sentence
    for section in 1.2 1.2.1 1.2.2; do
        sentence="$(awk -v section="$section" '
            /^##/ && index($0, "**" section " ") { found = 1; next }
            found && NF { print; exit }
        ' "$ROOT/Distro.md")"
        [ -n "$sentence" ]
        grep -qxF "$sentence" "$ROOT/Distro.md"
        grep -qxF "> $sentence" "$DOC"
    done
}

@test "release policy names YY.MM and the superseded section 1.17" {
    grep -qF 'YY.MM' "$DOC"
    local section
    section="$(sed -n '/^## Conflicts with Distro.md$/,/^## Open decisions$/p' "$DOC")"
    grep -qF '1.17' <<<"$section"
    grep -qF 'superseded' <<<"$section"
    grep -qF 'YY.MM' <<<"$section"
}

@test "release policy references promotion and signing lifecycle mechanisms" {
    grep -qF 'docs/promotion.md' "$DOC"
    grep -qF 'docs/signing-policy.md' "$DOC"
}

@test "release policy leaves support length first LTS and security process open" {
    local section
    section="$(sed -n '/^## Open decisions$/,$p' "$DOC")"
    grep -qF 'non-LTS support length' <<<"$section"
    grep -qF 'first LTS' <<<"$section"
    grep -qF 'security-response process' <<<"$section"
    grep -qF 'triages' <<<"$section"
    grep -qF 'disclosure contact' <<<"$section"
    grep -qF 'target response times' <<<"$section"
}

@test "release policy invents no non-LTS duration outside labelled assumptions" {
    [ -f "$DOC" ]
    local text
    text="$(grep -v 'Assumption' "$DOC")"
    ! grep -qiE 'non-LTS.*[0-9]+[[:space:]]+(month|year)' <<<"$text"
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

@test "every backticked release policy repository path exists" {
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
