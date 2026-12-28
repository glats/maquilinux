#!/usr/bin/env bash
# scripts/publish-console.sh - Publish a console ISO for the browser demo
#
# Usage: publish-console.sh <console-iso> <console-dir> <emulator-assets-dir>
#
# Stages <console-dir>/<version>-<sha8>/ with the ISO, its kernel and its
# initramfs, boot-tests that release, and only then points
# <console-dir>/manifest.json at it. A failure leaves the manifest untouched.
# <emulator-assets-dir> is static/try-assets of the website repository.
# Needs xorriso, jq, node and chromium.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"

if [[ $# -ne 3 ]]; then
    echo "Usage: $0 <console-iso> <console-dir> <emulator-assets-dir>" >&2
    exit 2
fi

iso="$1" console="$2" assets="$3"
name="${iso##*/}"

[[ -f "$iso" ]] || { log_error "ISO not found: $iso"; exit 1; }
[[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*\.iso$ ]] || { log_error "Unsupported ISO file name: $name"; exit 1; }
for asset in libv86.js v86.wasm seabios.bin vgabios.bin; do
    [[ -f "$assets/$asset" ]] || { log_error "Emulator asset not found: $assets/$asset"; exit 1; }
done

label="$(xorriso -indev "$iso" -pvd_info 2> /dev/null | sed -n 's/^Volume Id *: *//p')"
[[ "$label" =~ ^MAQUILINUX_([0-9]{2})([0-9]{2})$ ]] || { log_error "Not a Maqui Linux ISO, volume ID: '$label'"; exit 1; }
version="$((10#${BASH_REMATCH[1]})).$((10#${BASH_REMATCH[2]}))"

mkdir -p -- "$console"
staging="$(mktemp -d -- "$console/.staging.XXXXXX")"
pending=""
trap 'rm -rf -- "$staging"; [[ -z "$pending" ]] || rm -f -- "$pending"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

log_step "Staging $name ($version, $label)"
cp --reflink=auto -- "$iso" "$staging/$name"
xorriso -osirrox on -indev "$staging/$name" \
    -extract /boot/vmlinuz "$staging/vmlinuz" \
    -extract /boot/initramfs.img "$staging/initramfs.img" > /dev/null 2>&1 ||
    { log_error "Cannot extract the kernel and initramfs from $name"; exit 1; }
chmod 755 "$staging"
chmod 644 "$staging/$name" "$staging/vmlinuz" "$staging/initramfs.img"

sha="$(sha256sum "$staging/$name")"
release="$version-${sha:0:8}"

log_step "Boot-testing $release"
node "$SCRIPT_DIR/console-boot-test.mjs" "$assets" "$staging" "$name" "$label" "$version" ||
    { log_error "Boot test failed, manifest left unchanged"; exit 1; }

[[ -d "$console/$release" ]] || mv -T -- "$staging" "$console/$release"

pending="$(mktemp -- "$console/.manifest.XXXXXX")"
jq -n --arg version "$version" --arg label "$label" --arg release "$release" --arg name "$name" \
    --argjson size "$(stat -c %s -- "$console/$release/$name")" \
    '{version: $version, label: $label, iso: {path: "\($release)/\($name)", size: $size},
      kernel: "\($release)/vmlinuz", initramfs: "\($release)/initramfs.img"}' > "$pending"
chmod 644 "$pending"
mv -fT -- "$pending" "$console/manifest.json"
pending=""
log_ok "Published $release in $console"
