#!/usr/bin/env bats
# Tests for docs/oci-openrc.md and images/profiles/oci-openrc.list
#
# Verifies the profile has exactly 9 entries, the doc names the tag and
# user-only publication, and no OCI build/push script exists yet.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    DOC="$ROOT/docs/oci-openrc.md"
    PROFILE="$ROOT/images/profiles/oci-openrc.list"
}

EXPECTED_ENTRIES=(
    "filesystem"
    "maquilinux"
    "maquilinux-release"
    "openrc"
    "bash"
    "coreutils"
    "dnf5"
    "rpm"
    "ca-certificates"
    "curl"
)

@test "the OCI profile list exists" {
    [ -f "$PROFILE" ]
}

@test "the OCI profile list has exactly 9 entries, one per line" {
    [ -f "$PROFILE" ] || { echo "missing profile: images/profiles/oci-openrc.list"; return 1; }
    local count
    count="$(wc -l < "$PROFILE" | tr -d ' ')"
    [ "$count" -eq 9 ] || { echo "expected 9 lines, got $count"; return 1; }
    local i=0
    while IFS= read -r line; do
        [ "$line" = "${EXPECTED_ENTRIES[i]}" ] || { echo "line $((i+1)): expected '${EXPECTED_ENTRIES[i]}', got '$line'"; return 1; }
        i=$((i+1))
    done < "$PROFILE"
}

@test "the OCI document exists" {
    [ -f "$DOC" ]
}

@test "the document names the tag maqui:26.4-openrc" {
    grep -q "maqui:26.4-openrc" "$DOC" || { echo "missing tag maqui:26.4-openrc"; return 1; }
}

@test "the document names mql release compose oci-openrc" {
    grep -q "mql release compose oci-openrc" "$DOC" || { echo "missing 'mql release compose oci-openrc'"; return 1; }
}

@test "the document references oci-build-script and oci-publish-run from odd/gastown-campaign.md" {
    grep -q "oci-build-script" "$DOC" || { echo "missing oci-build-script"; return 1; }
    grep -q "oci-publish-run" "$DOC" || { echo "missing oci-publish-run"; return 1; }
    grep -q "odd/gastown-campaign.md" "$DOC" || { echo "missing odd/gastown-campaign.md link"; return 1; }
}

@test "the document states GHCR push is user-run only" {
    grep -qi "user.*run\|user.*push\|only.*user\|user.*authorized" "$DOC" || { echo "missing user-run only statement"; return 1; }
    grep -qi "ghcr" "$DOC" || { echo "missing GHCR"; return 1; }
}

@test "the document states no container has been built or pushed" {
    grep -qi "no container.*built\|no container.*pushed\|not.*built\|not.*pushed" "$DOC" || { echo "missing 'no container built or pushed' claim"; return 1; }
}

@test "no OCI build or push script exists in scripts/" {
    # Check that no scripts/oci-*.sh or similar exists
    local found=0
    for f in "$ROOT/scripts/"*.sh; do
        [ -f "$f" ] || continue
        local name
        name="$(basename "$f")"
        case "$name" in
            oci-*) found=1; break ;;
        esac
    done
    [ "$found" -eq 0 ] || { echo "found OCI script: $f"; return 1; }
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
        lib/*|scripts/*|docs/*|agent_docs/*|.github/*|tests/*|SPECS/*|SOURCES/*|odd/*|images/*) return 0 ;;
        *) return 1 ;;
    esac
}

@test "every repository path the document cites in backticks exists" {
    [ -f "$DOC" ] || { echo "missing document: docs/oci-openrc.md"; return 1; }
    local token missing=0
    while IFS= read -r token; do
        is_repo_path "$token" || continue
        if [ ! -e "$ROOT/$token" ]; then
            echo "cited but missing: $token" >&2
            missing=1
        fi
    done < <(grep -oE '\`[^\`]+\`' "$DOC" | sed -e 's/^\`//' -e 's/\`$//')
    [ "$missing" -eq 0 ]
}

@test "mql lint docs reports no violation for the document" {
    run "$ROOT/mql" lint docs "$DOC"
    [ "$status" -eq 0 ]
    [[ "$output" == *"0 violation(s)"* ]]
}