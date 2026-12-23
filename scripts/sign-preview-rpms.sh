#!/usr/bin/env bash
# sign-preview-rpms.sh — Single-run signing for the console preview RPMs
# Run this on rog after the one-time ceremony documented in docs/signing-policy.md.
# Usage: ./scripts/sign-preview-rpms.sh <automation-subkey-fingerprint>

set -euo pipefail

usage() {
    printf 'On rog: %s <automation-subkey-fingerprint>\n' "$0"
    printf 'Use the full 40-hex fingerprint from the one-time ceremony in docs/signing-policy.md. No offline disk is needed to sign.\n'
}

if [[ $# -eq 1 && ( $1 == --help || $1 == -h ) ]]; then
    usage
    exit 0
fi

host="$(hostname -s)"
if [[ "$host" != rog ]]; then
    printf 'Signing runs on rog, not %s. ThinkCentre builds the RPMs only.\n' "$host" >&2
    exit 1
fi

if [[ $# -ne 1 || ! "${1:-}" =~ ^[[:xdigit:]]{40}$ ]]; then
    usage >&2
    exit 2
fi

FINGERPRINT="${1^^}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/maqui-work.sh
source "$SCRIPT_DIR/lib/maqui-work.sh"
export MQL_SIGN_GNUPGHOME="$HOME/.gnupg-maqui-autosign"
if [[ ! -d "$MQL_SIGN_GNUPGHOME" ]]; then
    printf 'No automation keyring on rog. The release key holder must run the one-time ceremony in docs/signing-policy.md.\n' >&2
    exit 1
fi

# Copy RPMs from ThinkCentre
echo "=== Copy RPMs from ThinkCentre ==="
STAGING="$(mktemp -d "$MAQUI_WORK_DIR/sign/XXXXXXXX")"
mkdir -p "$STAGING/x86_64/stable" "$STAGING/noarch/stable"

echo "Copying from thinkcentre.lan..."
rsync -avz thinkcentre.lan:~/maqui-unify-builder-28ba563/checkout-60a34ee/RPMS/x86_64/lua-5.4.8-3.m264.x86_64.rpm "$STAGING/x86_64/stable/"
rsync -avz thinkcentre.lan:~/maqui-unify-builder-28ba563/checkout-60a34ee/RPMS/x86_64/rpm-sequoia-1.10.2-3.m264.x86_64.rpm "$STAGING/x86_64/stable/"
rsync -avz thinkcentre.lan:~/maqui-unify-builder-28ba563/checkout-60a34ee/RPMS/x86_64/rpm-6.0.1-5.m264.x86_64.rpm "$STAGING/x86_64/stable/"
rsync -avz thinkcentre.lan:~/maqui-unify-builder-28ba563/checkout-60a34ee/RPMS/noarch/maquilinux-release-26.4-9.m264.noarch.rpm "$STAGING/noarch/stable/"
rsync -avz thinkcentre.lan:~/maqui-unify-builder-28ba563/checkout-60a34ee/RPMS/x86_64/rust-1.85.0-1.m264.x86_64.rpm "$STAGING/x86_64/stable/"
rsync -avz thinkcentre.lan:~/maqui-unify-builder-28ba563/checkout-60a34ee/RPMS/x86_64/rust-cargo-1.85.0-1.m264.x86_64.rpm "$STAGING/x86_64/stable/"
rsync -avz thinkcentre.lan:~/maqui-unify-builder-28ba563/checkout-60a34ee/RPMS/x86_64/rust-rustc-1.85.0-1.m264.x86_64.rpm "$STAGING/x86_64/stable/"
rsync -avz thinkcentre.lan:~/maqui-unify-builder-28ba563/checkout-60a34ee/RPMS/x86_64/rust-std-1.85.0-1.m264.x86_64.rpm "$STAGING/x86_64/stable/"
rsync -avz thinkcentre.lan:~/maqui-unify-builder-28ba563/checkout-60a34ee/RPMS/x86_64/rust-toolchain-1.85.0-1.m264.x86_64.rpm "$STAGING/x86_64/stable/"
rsync -avz thinkcentre.lan:~/maqui-unify-builder-28ba563/checkout-60a34ee/RPMS/x86_64/tree-2.2.1-5.m264.x86_64.rpm "$STAGING/x86_64/stable/"

echo "RPMs staged in $STAGING"

# Sign
echo
echo "=== Sign RPMs ==="
export MQL_SIGN_FINGERPRINT="$FINGERPRINT"
export MQL_SIGN_REPO="$STAGING"
export MQL_SIGN_STAGING=""
export MQL_SIGN_UNATTENDED=1

"$SCRIPT_DIR/batch-sign-rpms.sh" --channel stable x86_64
"$SCRIPT_DIR/batch-sign-rpms.sh" --channel stable noarch

# Verify
echo
echo "=== Check signature metadata ==="
"$SCRIPT_DIR/verify-repo-signatures.sh" --expect "$FINGERPRINT" \
    "$STAGING/x86_64/stable" "$STAGING/noarch/stable"

echo
echo "=== Done ==="
echo "Signed RPMs are in: $STAGING/{x86_64,noarch}/stable/"
echo "Nothing was published. Cryptographic verification and release qualification are separate gates."