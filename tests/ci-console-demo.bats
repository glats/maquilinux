#!/usr/bin/env bats
# Browser demo step of `mql ci publish-iso`. The demo and publisher hosts are
# local directories behind ssh and rsync stubs; node (the boot test) and
# xorriso are stubbed.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    W="$BATS_TEST_TMPDIR"
    export W
    mkdir -p "$W/bin" "$W/assets" "$W/art" "$W/demo/iso/console" "$W/publisher/iso/console"
    echo '{"version":"old"}' > "$W/demo/iso/console/manifest.json"
    echo '{"version":"old"}' > "$W/publisher/iso/console/manifest.json"

    for file in libv86.js v86.wasm seabios.bin vgabios.bin; do echo "$file" > "$W/assets/$file"; done
    (cd "$W/assets" && sha256sum libv86.js v86.wasm seabios.bin vgabios.bin > SHA256SUMS)

    cat > "$W/bin/ssh" << 'STUB'
#!/usr/bin/env bash
host="$1"
shift
echo "$host $*" >> "$W/ssh.log"
cmd="$*"
exec bash -c "${cmd//\/srv\/glats\/nginx\/maquiroot/$W/$host}"
STUB
    cat > "$W/bin/rsync" << 'STUB'
#!/usr/bin/env bash
args=()
for arg in "$@"; do [[ "$arg" == -* ]] || args+=("$arg"); done
src="${args[0]}"
host="${args[1]%%:*}"
dest="${args[1]#*:}"
echo "$host $src $dest" >> "$W/rsync.log"
dest="${dest//\/srv\/glats\/nginx\/maquiroot/$W/$host}"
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
ci_setup_ssh() { echo "$1" >> "$W/setup.log"; }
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
    local -a demo_env=(MQL_DEMO_HOST=demo)
    [ -z "${WITHOUT_DEMO:-}" ] || demo_env=(-u MQL_DEMO_HOST -u MQL_CI_DEMO_HOST)
    run env -u MQL_REPO_SYNC_HOST -u MQL_CI_PUBLISHER_HOST "${demo_env[@]}" \
        PATH="$W/bin:$PATH" MQL_PUBLISHER_HOST=publisher MQL_DEMO_ASSETS_URL="file://$W/assets" \
        bash "$W/publish.sh" "$ROOT" --version 1.0 --artifact-dir art --output "$W/out" "$@"
}

only_host_contacted() {
    local host="$1" log
    for log in ssh rsync setup; do
        [ -s "$W/$log.log" ]
        [ "$(cut -d' ' -f1 "$W/$log.log" | sort -u)" = "$host" ]
    done
}

console_untouched() {
    local host
    for host in demo publisher; do
        [ "$(cat "$W/$host/iso/console/manifest.json")" = '{"version":"old"}' ]
        [ "$(ls -A "$W/$host/iso/console")" = manifest.json ]
        [ ! -e "$W/$host/iso/latest" ]
        [ ! -e "$W/$host/iso/history" ]
    done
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
    console="$W/demo/iso/console"
    [ "$(jq -r .iso.path "$console/manifest.json")" = "$release/maquilinux-1.0.iso" ]
    cmp "$W/art/maquilinux-1.0.iso" "$console/$release/maquilinux-1.0.iso"
    [ -f "$console/$release/vmlinuz" ]
    [ -f "$console/$release/initramfs.img" ]
    [ "$(ls -A "$console" | wc -l)" -eq 2 ]
    [ ! -e "$W/demo/iso/latest" ]
    [ ! -e "$W/demo/iso/history" ]
    [ "$(cat "$W/publisher/iso/console/manifest.json")" = '{"version":"old"}' ]
    [ "$(ls -A "$W/publisher/iso/console")" = manifest.json ]
    [ ! -e "$W/publisher/iso/latest" ]
    [ ! -e "$W/publisher/iso/history" ]
    ! grep -qE 'latest/|history/maquilinux-1\.0' "$W/ssh.log"
    only_host_contacted demo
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
    [ "$(cat "$W/demo/iso/console/manifest.json")" = '{"version":"old"}' ]
    [ "$(ls -A "$W/demo/iso/console")" = manifest.json ]
    [ ! -e "$W/demo/iso/latest" ]
    [ ! -e "$W/demo/iso/history" ]
    [ ! -e "$W/boot.log" ]
    only_host_contacted publisher
}

@test "a console dry run names the demo host and writes nothing" {
    artifact live-console
    publish --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"DRY RUN - Would publish the console release"* ]]
    [[ "$output" == *"Destination: demo:/srv/glats/nginx/maquiroot/iso/console/"* ]]
    [ ! -e "$W/ssh.log" ]
    [ ! -e "$W/rsync.log" ]
    [ ! -e "$W/setup.log" ]
    [ ! -e "$W/boot.log" ]
    console_untouched
}

@test "a console dry run without a demo host shows a placeholder and contacts nobody" {
    artifact live-console
    WITHOUT_DEMO=1 publish --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"Destination: <demo host not set>:/srv/glats/nginx/maquiroot/iso/console/"* ]]
    [ ! -e "$W/ssh.log" ]
    [ ! -e "$W/rsync.log" ]
    [ ! -e "$W/setup.log" ]
    [ ! -e "$W/boot.log" ]
    console_untouched
}

@test "a console ISO without a demo host fails before contacting any host" {
    artifact live-console
    WITHOUT_DEMO=1 publish
    [ "$status" -ne 0 ]
    [[ "$output" == *"DEMO_HOST is empty - set MQL_DEMO_HOST in mql.local or as a CI variable"* ]]
    [ ! -e "$W/ssh.log" ]
    [ ! -e "$W/rsync.log" ]
    [ ! -e "$W/setup.log" ]
    [ ! -e "$W/boot.log" ]
    console_untouched
}

@test "ci_demo_host prefers MQL_DEMO_HOST and falls back to MQL_CI_DEMO_HOST" {
    run env -u MQL_DEMO_HOST MQL_CI_DEMO_HOST=ci-demo MQL_PUBLISHER_HOST=publisher \
        bash -c 'MQL_PROJECT_ROOT=$1; source "$1/lib/ci.sh"; ci_demo_host' _ "$ROOT"
    [ "$status" -eq 0 ]
    [ "$output" = ci-demo ]
    run env MQL_DEMO_HOST=local-demo MQL_CI_DEMO_HOST=ci-demo MQL_PUBLISHER_HOST=publisher \
        bash -c 'MQL_PROJECT_ROOT=$1; source "$1/lib/ci.sh"; ci_demo_host' _ "$ROOT"
    [ "$status" -eq 0 ]
    [ "$output" = local-demo ]
}

@test "a MATE dry run keeps its latest and history plan" {
    artifact live-mate
    publish --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"latest/maquilinux-latest.iso"* ]]
    [ ! -e "$W/ssh.log" ]
    [ ! -e "$W/rsync.log" ]
    [ ! -e "$W/setup.log" ]
    [ ! -e "$W/boot.log" ]
    console_untouched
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
    [ "$(find "$W/demo/iso/console" -mindepth 1 -maxdepth 1 | wc -l)" -eq 1 ]
}
