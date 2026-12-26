#!/usr/bin/env bats
# Tests for the identity claims that live outside docs/DISTRO-IDENTITY.md
# (campaign identity-reconcile): agent_docs/distro-identity.md and README.md
# must not present unproven capabilities as proven ones, and the versions they
# state must be the ones declared in packages/.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    AGENT_DOC="$ROOT/agent_docs/distro-identity.md"
    README="$ROOT/README.md"
}

# The version a spec declares, e.g. spec_version gcc -> 15.2.0
spec_version() {
    sed -nE 's/^Version:[[:space:]]*//p' "$ROOT/packages/$1/$1.spec" | head -1 | tr -d '[:space:]'
}

# The row of a characteristics table that starts with the given label.
table_row() {
    grep -m1 "^| $1" "$2" || true
}

@test "neither file presents self-hosting as a proven capability" {
    for f in "$AGENT_DOC" "$README"; do
        for phrase in "self-hosting" \
                      "rebuilds itself" \
                      "can rebuild itself" \
                      "fully independent distribution"; do
            ! grep -qiF "$phrase" "$f" || {
                echo "$f still claims: $phrase"; return 1; }
        done
    done
}

@test "both files mark the rebuild goal as unproven and cite the roadmap" {
    for f in "$AGENT_DOC" "$README"; do
        grep -qiE 'not (a |yet )?proven' "$f" || {
            echo "$f does not mark the rebuild goal as unproven"; return 1; }
        grep -q 'EP01' "$f" || { echo "$f does not cite EP01"; return 1; }
        grep -q 'odd/roadmap\.md' "$f" || { echo "$f does not cite odd/roadmap.md"; return 1; }
    done
}

@test "the compiler version is the one declared in packages/gcc/gcc.spec" {
    spec_ver="$(spec_version gcc)"
    [ -n "$spec_ver" ] || { echo "gcc.spec has no Version field"; return 1; }
    row="$(table_row Compiler "$AGENT_DOC")"
    [ -n "$row" ] || { echo "no Compiler row in the agent identity table"; return 1; }
    printf '%s\n' "$row" | grep -qF 'packages/gcc/gcc.spec' || {
        echo "the Compiler row does not name packages/gcc/gcc.spec: $row"; return 1; }
    doc_ver="$(printf '%s\n' "$row" | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)*' | head -1)"
    [ -n "$doc_ver" ] || { echo "the Compiler row states no version: $row"; return 1; }
    [ "$doc_ver" = "$spec_ver" ] || {
        echo "the agent doc states compiler $doc_ver, gcc.spec declares $spec_ver"
        return 1
    }
}

@test "the kernel version is the one declared in packages/linux/linux.spec" {
    spec_ver="$(spec_version linux)"
    [ -n "$spec_ver" ] || { echo "linux.spec has no Version field"; return 1; }
    row="$(table_row Kernel "$AGENT_DOC")"
    [ -n "$row" ] || { echo "no Kernel row in the agent identity table"; return 1; }
    printf '%s\n' "$row" | grep -qF 'packages/linux/linux.spec' || {
        echo "the Kernel row does not name packages/linux/linux.spec: $row"; return 1; }
    doc_ver="$(printf '%s\n' "$row" | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)*' | head -1)"
    [ -n "$doc_ver" ] || { echo "the Kernel row states no version: $row"; return 1; }
    [ "$doc_ver" = "$spec_ver" ] || {
        echo "the agent doc states kernel $doc_ver, linux.spec declares $spec_ver"
        return 1
    }
}

@test "only the owned project domain is published" {
    for f in "$AGENT_DOC" "$README"; do
        ! grep -qiF 'maquilinux.com' "$f" || {
            echo "$f still lists maquilinux.com"; return 1; }
    done
    grep -q 'maquilinux\.org' "$AGENT_DOC" || {
        echo "agent_docs/distro-identity.md does not list maquilinux.org"; return 1; }
}

@test "both files name the same official platform set" {
    for f in "$AGENT_DOC" "$README"; do
        for token in 'DNF5' 'OpenRC' 'x86_64' 'i686'; do
            grep -qF "$token" "$f" || {
                echo "$f does not mention $token"; return 1; }
        done
    done
}
