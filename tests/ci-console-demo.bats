#!/usr/bin/env bats
# Browser demo step of `mql ci publish-iso`. The publisher is a local directory
# behind ssh and rsync stubs; node (the boot test) and xorriso are stubbed.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    W="$BATS_TEST_TMPDIR"
    export W
    mkdir -p "$W/bin" "$W/assets" "$W/art" "$W/publisher/iso/console"
    echo '{"version":"old"}' > "$W/publisher/iso/console/manifest.json"

    for file in libv86.js v86.wasm seabios.bin vgabios.bin; do echo "$file" > "$W/assets/$file"; done
    (cd "$W/assets" && sha256sum libv86.js v86.wasm seabios.bin vgabios.bin > SHA256SUMS)

    cat > "$W/bin/ssh" << 'STUB'
#!/usr/bin/env bash
shift
echo "$*" >> "$W/ssh.log"
cmd="$*"
exec bash -c "${cmd//\/srv\/glats\/nginx\/maquiroot/$W/publisher}"
STUB
    cat > "$W/bin/rsync" << 'STUB'
#!/usr/bin/env bash
args=()
for arg in "$@"; do [[ "$arg" == -* ]] || args+=("$arg"); done
src="${args[0]}"
dest="${args[1]#*:}"
dest="${dest//\/srv\/glats\/nginx\/maquiroot/$W/publisher}"
if [[ "$src" == */ ]]; then
    cp -a "$src." "$dest"
    [[ -z "${STUB_CORRUPT:-}" ]] || echo corrupt > "$dest/vmlinuz"
else
    cp -p "$src" "$dest"
fi
STUB
    cat > "$W/bin/xorriso" << 'STUB'
#!/usr/bin/env bash
case " $* " in
    *" -pvd_info "*) echo "Volume Id    : MAQUILINUX_2604" ;;
    *" -find "*) echo /LiveOS/squashfs.img ;;
    *)
        while (( $# )); do
            if [[ "$1" == -extract ]]; then echo stub > "$3"; shift 2; fi
            shift
        done ;;
esac
STUB
    printf '#!/usr/bin/env bash\necho run >> "$W/boot.log"\nexit "${STUB_BOOT:-0}"\n' > "$W/bin/node"
    printf '#!/usr/bin/env bash\n' > "$W/bin/chromium"
    chmod +x "$W/bin"/*

    cat > "$W/publish.sh" << 'STUB'
set -euo pipefail
export MQL_PROJECT_ROOT="$1"
shift
source "$MQL_PROJECT_ROOT/lib/ci.sh"
ci_validate_iso_size() { :; }
ci_setup_publisher_ssh() { :; }
ci_verify_published_iso() { :; }
ci_update_publisher_index() { :; }
command() {
    [[ "${1:-}" == -v && "${2:-}" == "${STUB_MISSING:-}" ]] && return 1
    builtin command "$@"
}
mql_ci publish-iso "$@"
STUB
}

artifact() {
    local profile="$1" iso="$W/art/maquilinux-1.0.iso" em="$ROOT/scripts/evidence-manifest.sh"
    echo "$profile iso" > "$iso"
    (cd "$W/art" && sha256sum maquilinux-1.0.iso > maquilinux-1.0.iso.sha256)
    "$em" init "$iso.evidence.json" --kind build --stage R1 --role builder --arch x86_64 \
        --git-revision aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
    "$em" add-input "$iso.evidence.json" "$ROOT/images/profiles/$profile.list" --name "images/profiles/$profile.list"
    "$em" add-artifact "$iso.evidence.json" "$iso"
    "$em" add-check "$iso.evidence.json" packages-signed 0 --command test
    "$em" finalize "$iso.evidence.json"
}

publish() {
    cd "$W"
    run env PATH="$W/bin:$PATH" MQL_PUBLISHER_HOST=publisher MQL_DEMO_ASSETS_URL="file://$W/assets" \
        bash "$W/publish.sh" "$ROOT" --version 1.0 --artifact-dir art --output "$W/out" "$@"
}

console_untouched() {
    [ "$(cat "$W/publisher/iso/console/manifest.json")" = '{"version":"old"}' ]
    [ "$(ls -A "$W/publisher/iso/console")" = manifest.json ]
    [ ! -e "$W/publisher/iso/latest" ]
    [ ! -e "$W/publisher/iso/history" ]
}

console_failed() {
    [ "$status" -ne 0 ]
    console_untouched
    grep -qx console_demo=failed "$W/out"
    [[ "$output" == *"CONSOLE RELEASE NOT PUBLISHED"* ]]
    [ -z "$(find "$W/art" -name '.console-demo.*')" ]
}

@test "a console ISO publishes only the console release and names it in the manifest" {
    artifact live-console
    publish
    [ "$status" -eq 0 ]
    grep -qx console_demo=updated "$W/out"
    release="26.4-$(sha256sum "$W/art/maquilinux-1.0.iso" | cut -c1-8)"
    console="$W/publisher/iso/console"
    [ "$(jq -r .iso.path "$console/manifest.json")" = "$release/maquilinux-1.0.iso" ]
    cmp "$W/art/maquilinux-1.0.iso" "$console/$release/maquilinux-1.0.iso"
    [ -f "$console/$release/vmlinuz" ]
    [ -f "$console/$release/initramfs.img" ]
    [ "$(ls -A "$console" | wc -l)" -eq 2 ]
    [ ! -e "$W/publisher/iso/latest" ]
    [ ! -e "$W/publisher/iso/history" ]
    ! grep -qE 'latest/|history/maquilinux-1\.0' "$W/ssh.log"
}

@test "a MATE ISO publishes latest and history and never touches the console manifest" {
    artifact live-mate
    publish
    [ "$status" -eq 0 ]
    grep -qx console_demo=skipped "$W/out"
    [ -f "$W/publisher/iso/latest/maquilinux-latest.iso" ]
    [ -f "$W/publisher/iso/latest/maquilinux-latest.iso.sha256" ]
    [ -f "$W/publisher/iso/history/maquilinux-1.0.iso" ]
    [ "$(cat "$W/publisher/iso/console/manifest.json")" = '{"version":"old"}' ]
    [ ! -e "$W/boot.log" ]
}

@test "a console dry run writes nothing on the publisher" {
    artifact live-console
    publish --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"DRY RUN - Would publish the console release"* ]]
    [ ! -e "$W/ssh.log" ]
    [ ! -e "$W/boot.log" ]
    console_untouched
}

@test "a MATE dry run keeps its latest and history plan" {
    artifact live-mate
    publish --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"latest/maquilinux-latest.iso"* ]]
    [ ! -e "$W/ssh.log" ]
    [ ! -e "$W/boot.log" ]
    [ "$(cat "$W/publisher/iso/console/manifest.json")" = '{"version":"old"}' ]
}

@test "a failed console boot test fails the job and keeps the previous manifest" {
    artifact live-console
    STUB_BOOT=1 publish
    console_failed
}

@test "a missing runner tool fails the console publish cleanly" {
    artifact live-console
    STUB_MISSING=chromium publish
    console_failed
    [[ "$output" == *"Missing runner tools for the demo boot test: chromium"* ]]
}

@test "an emulator asset that does not match SHA256SUMS is not used" {
    artifact live-console
    echo tampered > "$W/assets/v86.wasm"
    publish
    console_failed
    [ ! -e "$W/boot.log" ]
}

@test "an upload that does not match the tested release is discarded and keeps the manifest" {
    artifact live-console
    STUB_CORRUPT=1 publish
    console_failed
    [ "$(find "$W/publisher/iso/console" -mindepth 1 -maxdepth 1 | wc -l)" -eq 1 ]
}
