#!/usr/bin/env bats
# Tests for scripts/publish-console.sh. xorriso and node (the boot test) are
# stubbed: the contract under test is when the manifest changes.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    W="$BATS_TEST_TMPDIR"
    mkdir -p "$W/bin" "$W/assets" "$W/console"
    touch "$W/assets"/{libv86.js,v86.wasm,seabios.bin,vgabios.bin}
    cat > "$W/bin/xorriso" << 'STUB'
#!/usr/bin/env bash
if [[ " $* " == *" -pvd_info "* ]]; then
    echo "Volume Id    : ${STUB_LABEL:-MAQUILINUX_2604}"
    exit 0
fi
while (( $# )); do
    if [[ "$1" == -extract ]]; then echo stub > "$3"; shift 2; fi
    shift
done
STUB
    printf '#!/usr/bin/env bash\nexit "${STUB_BOOT:-0}"\n' > "$W/bin/node"
    chmod +x "$W/bin/xorriso" "$W/bin/node"
    PATH="$W/bin:$PATH"
    echo first > "$W/maqui.iso"
}

publish() {
    run "$ROOT/scripts/publish-console.sh" "$W/maqui.iso" "$W/console" "$W/assets"
}

@test "a passing release is published with the manifest contract" {
    publish
    [ "$status" -eq 0 ]
    release="26.4-$(sha256sum "$W/maqui.iso" | cut -c1-8)"
    run jq -c . "$W/console/manifest.json"
    [ "$output" = "{\"version\":\"26.4\",\"label\":\"MAQUILINUX_2604\",\"iso\":{\"path\":\"$release/maqui.iso\",\"size\":6},\"kernel\":\"$release/vmlinuz\",\"initramfs\":\"$release/initramfs.img\"}" ]
    cmp "$W/maqui.iso" "$W/console/$release/maqui.iso"
    [ "$(stat -c %a "$W/console/manifest.json" "$W/console/$release" | xargs)" = "644 755" ]
}

@test "a failed boot test keeps the previous manifest and leaves no release" {
    publish
    cp "$W/console/manifest.json" "$W/previous.json"
    echo second > "$W/maqui.iso"
    STUB_BOOT=1 publish
    [ "$status" -ne 0 ]
    cmp "$W/previous.json" "$W/console/manifest.json"
    [ "$(find "$W/console" -mindepth 1 -maxdepth 1 | wc -l)" -eq 2 ]
}

@test "a foreign volume ID is refused before anything is written" {
    STUB_LABEL=OTHER publish
    [ "$status" -ne 0 ]
    [ -z "$(ls -A "$W/console")" ]
}
