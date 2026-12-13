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
#   release-key-ceremony.sh add-autosign-subkey <offline-dir>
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

autosign_probe() {
    GNUPGHOME="$key_stage" gpgconf --kill gpg-agent || return
    printf 'Maqui unattended signing probe\n' |
        GNUPGHOME="$key_stage" gpg --batch --yes --pinentry-mode loopback --passphrase '' \
            --local-user "$new_key!" --output /dev/null --detach-sign
}

cleanup_autosign() {
    local dir
    for dir in "$restore" "$key_stage"; do
        [[ -n "$dir" && -d "$dir" ]] || continue
        GNUPGHOME="$dir" gpgconf --kill gpg-agent 2>/dev/null || true
        rm -rf -- "$dir"
    done
    [[ -z "$backup_stage" ]] || rm -f -- "$backup_stage"
    [[ -z "$public_stage" ]] || rm -f -- "$public_stage"
}

cmd_add_autosign_subkey() (
    set -euo pipefail
    umask 077
    local offline="$1" primary="$2" keyring latest dated backup_stamp before after new_key grip
    local restore='' key_stage='' backup_stage='' public_stage=''
    local -a backups
    keyring="${MAQUI_AUTOSIGN_GNUPGHOME:-$HOME/.gnupg-maqui-autosign}"
    [[ ! -e "$keyring" && ! -L "$keyring" ]] ||
        die "$keyring already holds a secret key or exists; select a new keyring for rotation"
    [[ -f "$offline/maqui-primary-and-subkeys.asc" ]] || die "offline backup is missing"
    offline="$(realpath -e -- "$offline")"
    [[ "$(realpath -m -- "$public_out")" != "$offline/"* ]] || die "the public output must be outside the offline backup directory"
    [[ ! -L "$public_out" && ( ! -e "$public_out" || -f "$public_out" ) ]] || die "the public output must be a regular file"
    backup_stamp="$(date -u +%Y%m%d)"
    dated="$offline/maqui-primary-and-subkeys-$backup_stamp.asc"
    [[ ! -e "$dated" && ! -L "$dated" ]] || die "$dated already exists; refusing to overwrite the backup"
    shopt -s nullglob
    LC_ALL=C
    backups=("$offline"/maqui-primary-and-subkeys-[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9].asc)
    latest="$offline/maqui-primary-and-subkeys.asc"
    if ((${#backups[@]})); then latest="${backups[-1]}"; fi

    trap cleanup_autosign EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    restore="$(mktemp -d)"
    key_stage="$(mktemp -d "$(dirname -- "$keyring")/.maqui-autosign.XXXXXXXX")"
    export GNUPGHOME="$restore"
    gpg --batch --import "$latest"
    before="$(gpg --batch --with-colons --list-secret-keys)"
    [[ "$(awk -F: '$1=="sec" {available=$15; next} $1=="fpr" && available!="" {if (available=="+") print $10; available=""}' <<<"$before")" == "$primary" ]] ||
        die "backup does not hold the pinned primary secret key"

    gpgx --quick-add-key "$primary" rsa4096 sign 1y
    after="$(gpg --batch --with-colons --list-secret-keys "$primary")"
    new_key="$(awk -F: -v before="$before" 'BEGIN {
        n=split(before, rows, "\n")
        for (i=1; i<=n; i++) {
            split(rows[i], fields, ":")
            if (fields[1]=="fpr") old[fields[10]]=1
        }
    }
        $1=="ssb" {sign=($12 ~ /s/ && $15=="+"); next}
        $1=="fpr" && sign {if (!old[$10]) print $10; sign=0}' <<<"$after")"
    [[ "$new_key" =~ ^[0-9A-F]{40}$ ]] || die "could not uniquely identify the new signing subkey"

    gpgx --export-secret-subkeys "$new_key!" |
        GNUPGHOME="$key_stage" gpg --batch --import
    if ! autosign_probe; then
        grip="$(GNUPGHOME="$key_stage" gpg --batch --with-colons --with-keygrip --list-secret-keys "$new_key!" |
            awk -F: '$1=="fpr" {matched=($10==fpr)} $1=="grp" && matched {print $10; exit}' fpr="$new_key")"
        [[ "$grip" =~ ^[0-9A-F]{40}$ ]] || die "could not locate the new subkey in the automation keyring"
        echo "In pinentry, unlock the new subkey and set its new passphrase to blank."
        GNUPGHOME="$key_stage" gpg-connect-agent "passwd $grip" /bye
        autosign_probe || die "the new subkey cannot sign unattended; nothing was installed"
    fi
    GNUPGHOME="$key_stage" gpgconf --kill gpg-agent

    backup_stage="$(mktemp "$offline/.maqui-primary-and-subkeys.XXXXXXXX")"
    [[ "$(stat -c %a -- "$backup_stage")" == 600 ]] ||
        die "offline backup media must expose files with mode 0600; check mount permissions"
    public_stage="$(mktemp "$(dirname -- "$public_out")/.maqui-public.XXXXXXXX")"
    gpgx --armor --export-secret-keys "$primary" >"$backup_stage"
    gpg --batch --armor --export "$primary" >"$public_stage"
    [[ -s "$backup_stage" && -s "$public_stage" ]] || die "GnuPG produced an empty export"
    chmod 644 "$public_stage"
    mv -T --no-clobber -- "$backup_stage" "$dated"
    [[ ! -e "$backup_stage" ]] || die "could not publish the new offline backup without overwriting"
    echo "offline backup: $dated"
    mv -T --no-clobber -- "$key_stage" "$keyring"
    [[ ! -e "$key_stage" ]] || die "automation keyring destination appeared; the new backup was retained"
    mv -T -- "$public_stage" "$public_out"
    echo "public key: $public_out"
    echo "automation keyring: $keyring"
    echo "automation signing fingerprint: $new_key"
)

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    case "${1:-}" in
        init) shift; cmd_init "$@" ;;
        strip-primary) cmd_strip_primary ;;
        status) cmd_status ;;
        add-autosign-subkey)
            [[ $# == 2 ]] || die "usage: add-autosign-subkey <offline-dir>"
            if [[ -t 0 && -z "${GPG_TTY:-}" ]]; then export GPG_TTY="$(tty)"; fi
            cmd_add_autosign_subkey "$2" 6CB659CAC733F22436B81DB25C5012D739130755
            ;;
        *) sed -n '2,25p' "$0"; exit 2 ;;
    esac
fi
