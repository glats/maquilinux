#!/usr/bin/env bash
# scripts/batch-sign-rpms.sh - Re-sign the RPMs of one repository channel with the release signing subkey
#
# Usage: batch-sign-rpms.sh [--dry-run] [--channel testing|stable] [arch]
#   arch      x86_64 (default) or i686
#   --channel which channel directory to sign (default: stable)
#   --dry-run list every RPM that would be signed with its current signer, the
#             target fingerprint and the count; never calls gpg or rpmsign and
#             modifies no file
#
# Signer config, runner-local (mql.local, mql.conf or the environment; the
# environment wins):
#   MQL_SIGN_FINGERPRINT  full 40-hex fingerprint of the signing subkey (required)
#   MQL_SIGN_GNUPGHOME    keyring holding the subkey (default: gpg's default)
#   MQL_SIGN_REPO         [host:]path of the release tree that holds <arch>/<channel>
#                         (default: the publisher target, see below)
#   MQL_SIGN_STAGING      directory the RPMs are pulled into; absent or empty
#                         (default: a per-run directory under MAQUI_WORK_DIR)
#   MAQUI_WORK_DIR        base for temporary work (default:
#                         ${XDG_CACHE_HOME:-$HOME/.cache}/maqui)
#   MAQUI_KEEP_WORK=1     keep per-run directories for debugging
# Publisher default for MQL_SIGN_REPO: MQL_REPO_SYNC_HOST (legacy, wins when
# set), else MQL_PUBLISHER_HOST, with MQL_REPO_SYNC_PATH/MQL_RELEASEVER.
#
# The passphrase is typed by the maintainer in pinentry; this script never
# reads, stores or prints it. MQL_SIGN_UNATTENDED=1 uses the dedicated automation keyring.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERIFY="$SCRIPT_DIR/verify-repo-signatures.sh"
ORIG_ARGS=("$@")
# shellcheck source=lib/maqui-work.sh
source "$SCRIPT_DIR/lib/maqui-work.sh"
trap maqui_cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

usage() {
    cat >&2 <<'EOF'
Usage: batch-sign-rpms.sh [--dry-run] [--channel testing|stable] [arch]

Config (mql.local or the environment): MQL_SIGN_FINGERPRINT (required, full
40-hex), MQL_SIGN_GNUPGHOME, MQL_SIGN_REPO, MQL_SIGN_STAGING, MQL_SIGN_UNATTENDED.
EOF
}

die() {
    echo "batch-sign-rpms: $*" >&2
    exit 1
}

dry_run=0
channel=stable
arch=x86_64
while (($#)); do
    case "$1" in
        --dry-run) dry_run=1; shift ;;
        --channel)
            [[ $# -ge 2 && ( "$2" == testing || "$2" == stable ) ]] || { usage; exit 2; }
            channel="$2"
            shift 2
            ;;
        -h|--help) usage; exit 0 ;;
        -*) echo "batch-sign-rpms: unknown option $1" >&2; usage; exit 2 ;;
        *) arch="$1"; shift ;;
    esac
done

load_runner_config() {
    local root="${MQL_PROJECT_ROOT:-$(dirname "$SCRIPT_DIR")}" file var
    local -A pre=()
    while IFS= read -r var; do
        pre[$var]="${!var}"
    done < <(compgen -e | grep '^MQL_' || true)
    set +u
    for file in "$root/mql.conf" "$root/mql.local"; do
        # shellcheck source=/dev/null
        [[ ! -f "$file" ]] || source "$file"
    done
    set -u
    for var in "${!pre[@]}"; do
        printf -v "$var" '%s' "${pre[$var]}"
    done
}
load_runner_config

fingerprint="${MQL_SIGN_FINGERPRINT:-}"
if [[ ! "$fingerprint" =~ ^[0-9A-Fa-f]{40}$ ]]; then
    die "MQL_SIGN_FINGERPRINT must be a full 40-hex fingerprint of the signing subkey (got '${fingerprint}'); a short key ID or user ID is refused"
fi
fingerprint="${fingerprint^^}"
key_id="${fingerprint: -16}"

repo="${MQL_SIGN_REPO:-}"
unattended="${MQL_SIGN_UNATTENDED:-0}"
if [[ "$unattended" == 1 ]]; then
    [[ -n "$repo" ]] || die "unattended signing requires MQL_SIGN_REPO; the publisher default is disabled"
    [[ -n "${MQL_SIGN_GNUPGHOME:-}" ]] || die "unattended signing requires MQL_SIGN_GNUPGHOME"
fi
if [[ -z "$repo" ]]; then
    publisher="${MQL_REPO_SYNC_HOST:-${MQL_PUBLISHER_HOST:-}}"
    if [[ -z "$publisher" ]]; then
        die "neither MQL_SIGN_REPO, MQL_REPO_SYNC_HOST nor MQL_PUBLISHER_HOST is set; name the publisher in mql.local or the environment"
    fi
    [[ -n "${MQL_REPO_SYNC_PATH:-}" && -n "${MQL_RELEASEVER:-}" ]] || die "MQL_REPO_SYNC_PATH and MQL_RELEASEVER are needed to derive the source from the publisher"
    repo="${publisher}:${MQL_REPO_SYNC_PATH}/${MQL_RELEASEVER}"
fi
source_dir="${repo%/}/${arch}/${channel}"

staging="${MQL_SIGN_STAGING:-}"
staging_created=0

prepare_staging() {
    if [[ -z "$staging" ]]; then
        maqui_temp_dir sign XXXXXX || die "could not create a staging directory under $MAQUI_WORK_DIR/sign"
        staging="$MAQUI_LAST_TEMP_DIR"
        staging_created=1
        return
    fi
    if [[ -e "$staging" ]]; then
        [[ -d "$staging" && -z "$(ls -A "$staging")" ]] || die "staging directory $staging exists and is not empty; refusing to reuse it"
    else
        mkdir -p "$staging"
        staging_created=1
    fi
}

cleanup_staging() {
    [[ "${MAQUI_KEEP_WORK:-0}" == "1" ]] && return 0
    [[ -n "$staging" && -d "$staging" ]] || return 0
    find "$staging" -maxdepth 1 -type f -name '*.rpm' -delete
    if ((staging_created)); then
        rmdir "$staging" 2>/dev/null || true
    fi
}

pull_source() {
    command -v rsync >/dev/null 2>&1 || die "rsync not found"
    rsync -a --include='*.rpm' --exclude='*' "${source_dir}/" "${staging}/" || die "pulling $source_dir failed"
}

is_remote() {
    [[ "$1" =~ ^[^/]+: ]]
}

# audit DIR: fill plan_* from the read-only signature audit of DIR
audit() {
    local out rc=0 signer path
    out="$("$VERIFY" "$1")" || rc=$?
    ((rc <= 1)) || die "signature audit of $1 failed (exit $rc)"
    plan_total=0
    plan_corrupt=0
    plan_current=0
    plan_lines=()
    while IFS=$'\t' read -r signer path; do
        [[ -n "$path" && "$signer" != '#'* ]] || continue
        plan_total=$((plan_total + 1))
        case "$signer" in
            CORRUPT) plan_corrupt=$((plan_corrupt + 1)); plan_lines+=("CORRUPT"$'\t'"$path") ;;
            "$key_id") plan_current=$((plan_current + 1)) ;;
            *) plan_lines+=("would sign"$'\t'"$signer"$'\t'"$path") ;;
        esac
    done <<<"$out"
}

report_plan() {
    local line
    for line in "${plan_lines[@]}"; do
        printf '%s\n' "$line"
    done
    echo "RPMs to sign: $((plan_total - plan_current - plan_corrupt)) of ${plan_total} (already signed by the target: ${plan_current})"
}

if ((dry_run)); then
    echo "=== Dry run: re-sign plan for ${arch}/${channel} ==="
    echo "source: $source_dir"
    echo "target fingerprint: $fingerprint"
    audit_dir="$source_dir"
    if is_remote "$source_dir"; then
        prepare_staging
        pull_source
        audit_dir="$staging"
    fi
    audit "$audit_dir"
    report_plan
    if ((plan_corrupt > 0)); then
        die "$plan_corrupt corrupt RPM(s); fix the repository before signing"
    fi
    cleanup_staging
    echo "dry-run: nothing was signed and nothing was modified"
    exit 0
fi

command -v gpg >/dev/null 2>&1 || die "gpg not found"
if [[ -n "${MQL_SIGN_GNUPGHOME:-}" ]]; then
    export GNUPGHOME="$MQL_SIGN_GNUPGHOME"
fi

check_signing_key() {
    local listing found type validity caps
    listing="$(gpg --batch --with-colons --fixed-list-mode --list-secret-keys "$fingerprint" 2>/dev/null)" || listing=""
    found="$(awk -F: -v fpr="$fingerprint" '
        $1 ~ /^(sec|ssb)$/ { type = $1; validity = $2; caps = $12; next }
        $1 == "fpr" && $10 == fpr { print type, validity, (caps == "" ? "-" : caps); exit }
    ' <<<"$listing")"
    [[ -n "$found" ]] || die "signing key $fingerprint is not in the secret keyring${GNUPGHOME:+ ($GNUPGHOME)}"
    read -r type validity caps <<<"$found"
    [[ "$type" == ssb ]] || die "$fingerprint is not a subkey; the primary key stays offline and only a signing subkey may sign"
    case "$validity" in
        e) die "signing subkey $fingerprint has expired" ;;
        r) die "signing subkey $fingerprint has been revoked" ;;
        d|i) die "signing subkey $fingerprint is disabled or invalid" ;;
    esac
    [[ "$caps" == *s* ]] || die "subkey $fingerprint cannot sign (capabilities: $caps)"
}
check_signing_key

if ! command -v rpmsign >/dev/null 2>&1; then
    if [[ -z "${MQL_SIGN_IN_NIX:-}" ]] && command -v nix >/dev/null 2>&1; then
        MQL_SIGN_IN_NIX=1 exec nix shell nixpkgs#rpm -c "$0" "${ORIG_ARGS[@]}"
    fi
    die "rpmsign not found"
fi

if [[ -z "${GPG_TTY:-}" ]] && tty -s 2>/dev/null; then
    GPG_TTY="$(tty)"
    export GPG_TTY
fi

echo "=== Re-signing ${arch}/${channel} with ${fingerprint} ==="
echo "[1/5] Pulling RPMs from $source_dir"
prepare_staging
pull_source

echo "[2/5] Auditing the pulled RPMs"
audit "$staging"
if ((plan_total == 0)); then
    echo "No RPMs found, nothing to do"
    cleanup_staging
    exit 0
fi
((plan_corrupt == 0)) || die "$plan_corrupt corrupt RPM(s) in $staging; nothing was signed"
report_plan

echo "[3/5] Signing"
define_args=(--define "_gpg_name ${fingerprint}!")
if [[ -n "${MQL_SIGN_GNUPGHOME:-}" ]]; then
    define_args+=(--define "_gpg_path ${MQL_SIGN_GNUPGHOME}")
fi
sign_flags=()
if [[ "$unattended" == 1 ]]; then
    define_args+=(--define "_openpgp_sign gpg" --define "_openpgp_sign_id ${fingerprint}!"
        --define "_gpg_sign_cmd_extra_args --batch --pinentry-mode loopback --passphrase ''")
    rpm_version="$(rpmsign --version)"
    if [[ "$rpm_version" =~ ^RPM[[:space:]]version[[:space:]]([0-9]+)\. ]] &&
        ((BASH_REMATCH[1] >= 6)); then
        sign_flags+=(--rpmv4)
    fi
fi
signed=0
for line in "${plan_lines[@]}"; do
    rpm_file="$staging/$(basename "${line##*$'\t'}")"
    echo "  Signing: $(basename "$rpm_file")"
    rpmsign "${define_args[@]}" "${sign_flags[@]}" --resign "$rpm_file" || die "rpmsign failed on $rpm_file; nothing was pushed"
    signed=$((signed + 1))
done

echo "[4/5] Verifying the staged RPMs against $fingerprint"
"$VERIFY" --expect "$fingerprint" "$staging" || die "verification failed; nothing was pushed"

echo "[5/5] Pushing signed RPMs back to $source_dir"
rsync -a --checksum --include='*.rpm' --exclude='*' "${staging}/" "${source_dir}/" || die "push to $source_dir failed; nothing was pushed"
cleanup_staging

echo "=== Done. ${signed} RPM(s) signed, $((plan_total - signed)) already carried the target signature. ==="
