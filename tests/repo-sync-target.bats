#!/usr/bin/env bats
# Tests for the publisher-host contract (ODD roles-not-machines T16): the host
# that packages are synced to comes from runner-local config, never from a
# versioned default. Covers lib/common.sh get_repo_sync_target, mql.conf, and
# scripts/batch-sign-rpms.sh.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    W="$BATS_TEST_TMPDIR"
    mkdir -p "$W"
}

# source_common_target <env...>: source lib/common.sh in a subshell and print
# get_repo_sync_target's output. stderr is dropped so the bc-dependent bash
# version warning (absent on hosts without bc) never leaks into $output.
source_common_target() {
    env "$@" bash -c 'source "$1" 2>/dev/null; get_repo_sync_target' _ "$ROOT/lib/common.sh"
}

@test "MQL_REPO_SYNC_HOST wins over MQL_PUBLISHER_HOST" {
    run source_common_target \
        MQL_REPO_SYNC_HOST=repo-sync.example.invalid \
        MQL_PUBLISHER_HOST=publisher.example.invalid
    [ "$status" -eq 0 ]
    [[ "$output" == "repo-sync.example.invalid:/srv/glats/nginx/repo/linux/maquilinux/26.4" ]]
}

@test "MQL_PUBLISHER_HOST is used when MQL_REPO_SYNC_HOST is unset" {
    run env -u MQL_REPO_SYNC_HOST \
        MQL_PUBLISHER_HOST=publisher.example.invalid \
        bash -c 'source "$1" 2>/dev/null; get_repo_sync_target' _ "$ROOT/lib/common.sh"
    [ "$status" -eq 0 ]
    [[ "$output" == "publisher.example.invalid:/srv/glats/nginx/repo/linux/maquilinux/26.4" ]]
}

@test "with neither host set the target has no host: prefix" {
    run env -u MQL_REPO_SYNC_HOST -u MQL_PUBLISHER_HOST \
        bash -c 'source "$1" 2>/dev/null; get_repo_sync_target' _ "$ROOT/lib/common.sh"
    [ "$status" -eq 0 ]
    [[ "$output" == "/srv/glats/nginx/repo/linux/maquilinux/26.4" ]]
    [[ "$output" != *":"* ]]
}

@test "mql.conf names no machine" {
    # mql.local (the config filename) is not a machine name, so it is ignored.
    run bash -c 'grep -nE "\b[A-Za-z0-9-]+\.local\b" "$1" | grep -vE "mql\.local"' _ "$ROOT/mql.conf"
    [ "$status" -ne 0 ]
}

@test "batch-sign-rpms.sh fails without a publisher host and never calls rsync" {
    # A stub rsync that records every invocation and succeeds.
    cat > "$W/rsync" <<EOF
#!/bin/sh
echo "rsync \$*" >> "$W/rsync-calls"
exit 0
EOF
    chmod +x "$W/rsync"
    : > "$W/rsync-calls"

    mkdir -p "$W/cfg"
    run env -u MQL_REPO_SYNC_HOST -u MQL_PUBLISHER_HOST -u MQL_SIGN_REPO \
        PATH="$W:$PATH" MQL_PROJECT_ROOT="$W/cfg" \
        MQL_SIGN_FINGERPRINT=BB48C18B6EC88389933F17A2EE26817981F8024A \
        bash "$ROOT/scripts/batch-sign-rpms.sh"

    [ "$status" -ne 0 ]
    [[ "$output" == *"MQL_PUBLISHER_HOST"* ]]
    [ ! -s "$W/rsync-calls" ]
}
