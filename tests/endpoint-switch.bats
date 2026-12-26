#!/usr/bin/env bats
# Offline endpoint migration contract. Never contact the public hosts.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    URL='https://repo.maquilinux.org/linux/maquilinux'
    unset MQL_REPO_URL MQL_COMMON_SOURCED MQL_LINT_LEGACY_DOMAINS MQL_LINT_PRIVATE_PATTERNS
}

ENDPOINT_FILES=(
    packages/maquilinux-release/sources/maquilinux.repo mql.conf lib/common.sh mql lib/ci.sh
    scripts/publish-rootfs.sh scripts/server-update-index.sh
    .github/workflows/build-rpms-v2.yml .github/workflows/iso.yml
    .github/workflows/publish-iso.yml .github/workflows/publish-rootfs.yml
    README.md CONTRIBUTING.md agent_docs/backup-flow.md
    agent_docs/mql-cli-reference.md agent_docs/release-engineering.md
    docs/agents/standalone-developer.md docs/builder-delivery.md
    packages/maquilinux-release/maquilinux-release.spec
)

@test "shipped repository uses the canonical baseurl and keeps signature checks" {
    local baseurl
    baseurl="$(sed -n 's/^baseurl=//p' "$ROOT/packages/maquilinux-release/sources/maquilinux.repo")"
    [ "$baseurl" = "$URL/\$releasever/\$basearch/stable" ]
    grep -qxF 'gpgcheck=1' "$ROOT/packages/maquilinux-release/sources/maquilinux.repo"
}

@test "project config and common library default use the canonical repository" {
    run bash -c 'source "$1/mql.conf"; printf "%s\n" "$MQL_REPO_URL"' _ "$ROOT"
    [ "$status" -eq 0 ]
    [ "$output" = "$URL" ]
    run bash -c 'source "$1/lib/common.sh"; get_repo_url' _ "$ROOT"
    [ "$status" -eq 0 ]
    [ "$output" = "$URL" ]
}

@test "mql config displays the canonical configured URL and fallback" {
    # Isolate from mql.local and caller overrides, without changing the checkout.
    local config dir
    for config in configured fallback; do
        dir="$BATS_TEST_TMPDIR/$config"
        mkdir -p "$dir/lib"
        cp "$ROOT/mql" "$dir/mql"
        cp "$ROOT/lib/common.sh" "$dir/lib/common.sh"
        if [ "$config" = configured ]; then
            cp "$ROOT/mql.conf" "$dir/mql.conf"
        fi
        run bash "$dir/mql" config
        [ "$status" -eq 0 ]
        [[ "$output" == *"MQL_REPO_URL     = $URL"* ]]
    done
}

@test "all migration scope files are free of EP-LEGACY findings" {
    local file files=()
    for file in "${ENDPOINT_FILES[@]}"; do
        files+=("$ROOT/$file")
    done
    run "$ROOT/mql" lint endpoints --report "${files[@]}"
    [ "$status" -eq 0 ]
    [[ "$output" != *"EP-LEGACY"* ]]
}

@test "release package is past 4.m264 and keeps the canonical endpoint changelog entry" {
    local spec="$ROOT/packages/maquilinux-release/maquilinux-release.spec" entry release
    release="$(sed -n 's/^Release:[[:space:]]*\([0-9]\+\)\.m264%{?dist}$/\1/p' "$spec")"
    [ "$release" -ge 4 ]
    entry="$(awk '/^%changelog$/ { inside=1; next }
        inside && /^\* / { print_entry = ($0 ~ /26\.4-4\.m264/) }
        inside && print_entry { print }' "$spec")"
    [[ "$entry" == *'26.4-4.m264'* ]]
    [[ "$entry" == *'repo.maquilinux.org'* ]]
}
