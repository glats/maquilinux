#!/usr/bin/env bats
# Tests for docs/DISTRO-IDENTITY.md (campaign identity-reconcile):
# every factual claim in the identity document is either backed by evidence
# found in this repository or explicitly marked as a goal or planned item.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    DOC="$ROOT/docs/DISTRO-IDENTITY.md"
}

# The public project names the document is allowed to publish.
canonical_hosts() {
    printf '%s\n' maquilinux.org repo.maquilinux.org download.maquilinux.org
}

# The host the shipped repository file points at today. It is read from the
# file itself so the test never has to hardcode a legacy domain.
shipped_repo_host() {
    sed -nE 's|.*baseurl=https?://([^/]+)/.*|\1|p' "$ROOT/SOURCES/maquilinux.repo" | head -1
}

# The body of one section of the document.
section() {
    awk -v want="$1" '
        $0 == want { inside = 1 }
        inside && /^## / && $0 != want { exit }
        inside { print }
    ' "$DOC"
}

@test "the document cites the roadmap and the cited path exists" {
    grep -q 'odd/roadmap\.md' "$DOC" || {
        echo "docs/DISTRO-IDENTITY.md does not cite odd/roadmap.md"; return 1; }
    [ -f "$ROOT/odd/roadmap.md" ] || { echo "odd/roadmap.md does not exist"; return 1; }
}

@test "the compiler version stated in the document matches SPECS/gcc.spec" {
    spec_ver="$(sed -nE 's/^Version:[[:space:]]*//p' "$ROOT/SPECS/gcc.spec" | head -1 | tr -d '[:space:]')"
    [ -n "$spec_ver" ] || { echo "SPECS/gcc.spec has no Version field"; return 1; }
    row="$(grep -m1 '^| Compiler' "$DOC" || true)"
    [ -n "$row" ] || { echo "no Compiler row in the characteristics table"; return 1; }
    doc_ver="$(printf '%s\n' "$row" | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)*' | head -1)"
    [ "$doc_ver" = "$spec_ver" ] || {
        echo "document states compiler $doc_ver, SPECS/gcc.spec declares $spec_ver"; return 1; }
}

@test "the kernel version stated in the document matches SPECS/linux.spec" {
    spec_ver="$(sed -nE 's/^Version:[[:space:]]*//p' "$ROOT/SPECS/linux.spec" | head -1 | tr -d '[:space:]')"
    [ -n "$spec_ver" ] || { echo "SPECS/linux.spec has no Version field"; return 1; }
    row="$(grep -m1 '^| Kernel' "$DOC" || true)"
    [ -n "$row" ] || { echo "no Kernel row in the characteristics table"; return 1; }
    doc_ver="$(printf '%s\n' "$row" | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)*' | head -1)"
    [ "$doc_ver" = "$spec_ver" ] || {
        echo "document states kernel $doc_ver, SPECS/linux.spec declares $spec_ver"; return 1; }
}

@test "the legacy repository host is never presented without a transition marker" {
    legacy="$(shipped_repo_host)"
    [ -n "$legacy" ] || { echo "no baseurl in SOURCES/maquilinux.repo"; return 1; }
    n=0
    while IFS= read -r line; do
        n=$((n + 1))
        case "$line" in
            *"$legacy"*) ;;
            *) continue ;;
        esac
        printf '%s\n' "$line" | grep -qiE 'legacy|transition' || {
            echo "line $n names the legacy host without a legacy/transition marker: $line"
            return 1; }
    done < "$DOC"
}

@test "the update mechanism names only canonical public project names" {
    row="$(grep -m1 '^| Update mechanism' "$DOC" || true)"
    [ -n "$row" ] || { echo "no Update mechanism row"; return 1; }
    hosts="$(printf '%s\n' "$row" | grep -oE '[A-Za-z0-9][A-Za-z0-9.-]*\.(org|com|net|io|dev)' | sort -u)"
    for h in $hosts; do
        canonical_hosts | grep -qxF "$h" || {
            echo "the update mechanism names a host that is not a public project name: $h"
            return 1; }
    done
    printf '%s\n' "$row" | grep -qiE 'legacy|transition' || {
        echo "the update mechanism does not mark the legacy/transition state"; return 1; }
}

@test "the document does not claim a fixed number of packaging specifications" {
    ! grep -q '100 packaging specifications' "$DOC" || {
        echo "the document claims a fixed specification count"; return 1; }
}

@test "the document says forks may add init systems and architectures the team does not support" {
    text="$(section '## Scope and status')"
    [ -n "$text" ] || { echo "no Scope and status section"; return 1; }
    printf '%s\n' "$text" | grep -qi 'fork' || { echo "no mention of forks"; return 1; }
    printf '%s\n' "$text" | grep -qi 'init system' || { echo "no mention of init systems"; return 1; }
    printf '%s\n' "$text" | grep -qi 'architecture' || { echo "no mention of architectures"; return 1; }
    printf '%s\n' "$text" | grep -qi 'not supported' || {
        echo "no statement that such additions are unsupported"; return 1; }
}
