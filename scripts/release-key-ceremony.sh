#!/usr/bin/env bash
# release-key-ceremony.sh - create the Maqui release key with an offline primary
# key and a signing subkey, and keep only the subkey on the signing host.
#
# The passphrase is typed by the maintainer in pinentry. This script never reads,
# stores or prints it, and no automation may run it unattended.
#
# Usage:
#   release-key-ceremony.sh init <offline-dir>   create the key, back it up, verify the backup
#   release-key-ceremony.sh strip-primary        remove the primary secret key from this host
#   release-key-ceremony.sh status               show which secret keys this host holds
#
# Environment:
#   MAQUI_GNUPGHOME   dedicated keyring (default ~/.gnupg-maqui-release)
#   MAQUI_KEY_UID     key identity (default "Maqui Linux Release <release@maquilinux.org>")
#   MAQUI_PUBLIC_OUT  where the public key is written (default ~/RPM-GPG-KEY-maquilinux)
#   MAQUI_GPG_EXTRA   extra gpg arguments, for tests only
#
# Moving to another signing host later: copy the file written by strip-primary
# (maqui-signing-subkey.asc) and import it there. To replace the subkey instead,
# restore the offline backup in a temporary keyring, add a new subkey with
# gpg --quick-add-key <fingerprint> rsa4096 sign 2y, revoke the old one, export
# the new subkey only, and publish the unchanged primary fingerprint.

set -euo pipefail

export GNUPGHOME="${MAQUI_GNUPGHOME:-$HOME/.gnupg-maqui-release}"
uid="${MAQUI_KEY_UID:-Maqui Linux Release <release@maquilinux.org>}"
public_out="${MAQUI_PUBLIC_OUT:-$HOME/RPM-GPG-KEY-maquilinux}"
read -r -a extra <<<"${MAQUI_GPG_EXTRA:-}"
verify_dir=""

gpgx() { gpg "${extra[@]}" "$@"; }

die() {
    echo "release-key-ceremony: $*" >&2
    exit 1
}

fingerprint() {
    gpg --list-keys --with-colons "$uid" 2>/dev/null | awk -F: '/^fpr:/ { print $10; exit }'
}

primary_present() {
    gpg --list-secret-keys 2>/dev/null | grep -q '^sec '
}

cmd_init() {
    local offline="${1:-}"
    [[ -n "$offline" && -d "$offline" ]] || die "init needs an existing offline directory, for example a mounted encrypted drive"
    case "$(readlink -f "$offline")" in
        "$(readlink -f "$GNUPGHOME")"*) die "the offline directory must not be inside the working keyring" ;;
    esac
    if [[ -d "$GNUPGHOME" ]] && gpg --list-secret-keys 2>/dev/null | grep -q '^sec'; then
        die "$GNUPGHOME already holds a secret key; refusing to create another"
    fi
    mkdir -p "$GNUPGHOME"
    chmod 700 "$GNUPGHOME"
    printf 'default-cache-ttl 60\nmax-cache-ttl 300\n' >"$GNUPGHOME/gpg-agent.conf"
    chmod 600 "$GNUPGHOME/gpg-agent.conf"

    echo "== primary key (certify only, no expiry)"
    gpgx --quick-generate-key "$uid" rsa4096 cert never
    local fpr
    fpr="$(fingerprint)"
    [[ -n "$fpr" ]] || die "could not read the new fingerprint"

    echo "== signing subkey (2 years)"
    gpgx --quick-add-key "$fpr" rsa4096 sign 2y

    echo "== revocation certificate (written by gpg when the key was created)"
    cp "$GNUPGHOME/openpgp-revocs.d/$fpr.rev" "$offline/maqui-release-revoke.txt" || die "gpg did not leave a revocation certificate"
    [[ -s "$offline/maqui-release-revoke.txt" ]] || die "the revocation certificate is empty"

    echo "== public key"
    gpg --armor --export "$fpr" >"$public_out"

    echo "== offline backup of the primary and subkeys"
    gpgx --armor --export-secret-keys "$fpr" >"$offline/maqui-primary-and-subkeys.asc"
    [[ -s "$offline/maqui-primary-and-subkeys.asc" ]] || die "the offline backup was not written"
    chmod 600 "$offline/maqui-primary-and-subkeys.asc" "$offline/maqui-release-revoke.txt"

    echo "== verifying the backup in a temporary keyring (you will be asked for the passphrase)"
    verify_dir="$(mktemp -d)"
    chmod 700 "$verify_dir"
    trap 'rm -rf "$verify_dir"' EXIT
    GNUPGHOME="$verify_dir" gpg --batch --import "$offline/maqui-primary-and-subkeys.asc" >/dev/null 2>&1
    [[ "$(GNUPGHOME="$verify_dir" gpg --list-keys --with-colons | awk -F: '/^fpr:/ { print $10; exit }')" == "$fpr" ]] || die "the backup holds a different key"
    echo test | GNUPGHOME="$verify_dir" gpgx --clearsign -u "$fpr" >/dev/null || die "the backup cannot sign: do not continue"
    GNUPGHOME="$verify_dir" gpgconf --kill gpg-agent 2>/dev/null || true

    echo
    echo "primary fingerprint: $fpr"
    echo "public key:          $public_out"
    echo "offline backup:      $offline/maqui-primary-and-subkeys.asc (move it off this host)"
    echo "revocation:          $offline/maqui-release-revoke.txt (to use it, remove the ':' in front of the BEGIN line, then gpg --import it)"
    echo "next: release-key-ceremony.sh strip-primary"
}

cmd_strip_primary() {
    local fpr
    fpr="$(fingerprint)"
    [[ -n "$fpr" ]] || die "no key found in $GNUPGHOME"
    primary_present || die "the primary secret key is already absent"
    read -r -p "Did init verify the offline backup and did you move it off this host? Type yes: " answer
    [[ "$answer" == "yes" ]] || die "aborted"
    local sub="$GNUPGHOME/../maqui-signing-subkey.asc"
    sub="$(readlink -m "$sub")"
    (umask 077 && gpgx --armor --export-secret-subkeys "$fpr" >"$sub")
    [[ -s "$sub" ]] || die "the subkey export is empty; nothing was deleted"
    chmod 600 "$sub"
    gpgx --batch --yes --delete-secret-keys "$fpr"
    gpgx --batch --import "$sub" >/dev/null 2>&1
    if primary_present; then
        die "the primary secret key is still present after the import"
    fi
    echo "primary removed from this host; the signing subkey stays."
    echo "subkey export (for a new host): $sub"
}

cmd_status() {
    gpg --list-secret-keys --with-subkey-fingerprints
    if primary_present; then
        echo "this host holds the PRIMARY secret key"
    elif gpg --list-secret-keys 2>/dev/null | grep -q '^sec#'; then
        echo "this host holds only the signing subkey (primary is offline)"
    else
        echo "this host holds no secret key"
    fi
}

case "${1:-}" in
    init) shift; cmd_init "$@" ;;
    strip-primary) cmd_strip_primary ;;
    status) cmd_status ;;
    *) sed -n '2,25p' "$0"; exit 2 ;;
esac
