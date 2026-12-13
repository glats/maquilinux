#!/usr/bin/env bats

setup() {
    repo="$BATS_TEST_TMPDIR/repo"
    mkdir -p "$repo/lib" "$repo/bin"
    cp "$BATS_TEST_DIRNAME/../"{mql,mql.conf} "$repo/"
    cp "$BATS_TEST_DIRNAME/../lib/common.sh" "$repo/lib/"
    printf 'MQL_ROOTFS=%s/local\n' "$repo" > "$repo/mql.local"
    cat > "$repo/bin/mountpoint" <<'EOF'
#!/usr/bin/env bash
case ${!#} in
    /run/media/*|/media/*) exit 0 ;;
    *) exit 1 ;;
esac
EOF
    chmod +x "$repo/bin/mountpoint"
    export PATH="$repo/bin:$PATH"
}

@test "explicit rootfs wins over local config and removable mounts" {
    run env USER=fixture MQL_ROOTFS="$repo/root" "$repo/mql" config
    [ "$status" -eq 0 ]
    [[ "$output" == *"MQL_ROOTFS       = $repo/root"* ]]
}

@test "an unmounted configured rootfs works without USER" {
    run env -u USER -u MQL_ROOTFS "$repo/mql" config
    [ "$status" -eq 0 ]
    [[ "$output" == *"MQL_ROOTFS       = $repo/local"* ]]
}
