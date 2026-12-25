#!/usr/bin/env bash
set -euo pipefail

SELF="$(readlink -f -- "${BASH_SOURCE[0]}")"
SELF_DIR="$(dirname -- "$SELF")"

SESSION_ROOT="${MQL_SESSION_ROOT:-$SELF_DIR}"
STAGE_DIR="${MQL_STAGE_DIR:-$SELF_DIR/stage}"
BOOTSTRAP="${MQL_BOOTSTRAP:-$STAGE_DIR/scripts/thinkcentre-dev-bootstrap.sh}"
ORDER_FILE="${MQL_BOOTSTRAP_ORDER:-$STAGE_DIR/scripts/data/mate-bootstrap-order.txt}"
STAGE_SPECS="${MQL_STAGE_SPECS:-$STAGE_DIR/SPECS}"
STAGE_PACKAGES="${MQL_STAGE_PACKAGES:-$STAGE_DIR/packages}"
STAGE_SOURCES="${MQL_STAGE_SOURCES:-$STAGE_DIR/SOURCES}"
CERT_DIR="${MQL_CERT_DIR:-$STAGE_SOURCES}"
EXT_MNT="${MQL_EXT_MNT:-/run/media/glats/maquilinux}"
EXT_LABEL="${MQL_EXT_LABEL:-maquilinux}"
PRIVATE_DIR="${MQL_PRIVATE_DIR:-$SESSION_ROOT/evidence/private-mate-ohswI2}"
WORK_DIR="${MQL_WORK_DIR:-$EXT_MNT/dev-private-mate}"
CHECKOUT_DIR="${MQL_CHECKOUT:-$STAGE_DIR}"
LOCK_FILE="${MQL_LOCK_FILE:-$SESSION_ROOT/chain.lock}"
TOOLCHAIN_SUMS="${MQL_TOOLCHAIN_SUMS:-$PRIVATE_DIR/staging/toolchain-20261219-214635/SHA256SUMS}"
SEED_DIR="${MQL_SEED_DIR:-$WORK_DIR/rootfs/base}"
ROOTFS_DIR="${MQL_PRIVATE_ROOTFS:-$WORK_DIR/rootfs}"
SNAPSHOT_DIR="${MQL_PRIVATE_SNAPSHOTS:-$WORK_DIR/snapshots}"
REPO_DEST="${MQL_PRIVATE_REPO_DEST:-$WORK_DIR/repo}"
LOG_DIR="${MQL_RUN_LOG_DIR:-$WORK_DIR/logs}"
STATE_FILE="${MQL_RUN_STATE:-$WORK_DIR/run-state.txt}"
RPM_STAGE="${MQL_RPM_STAGE:-$WORK_DIR/rpms-out}"

CERT_GLOB="RPM-GPG-KEY-maquilinux*"
PRIMARY_FP="6CB659CAC733F22436B81DB25C5012D739130755"

DRY_RUN=0
MODE="run"
PROMPT_TIMEOUT="${MQL_SIGN_WAIT:-0}"
SIGN_WAIT_POLL="${MQL_SIGN_POLL:-10}"

usage() {
    cat <<'EOF'
Usage: run.sh [command]

Commands:
  (none)        run or resume the whole bootstrap chain
  status        show progress, disk usage and the next action
  --dry-run     print every step without changing anything
  --sign-wait N wait up to N seconds for the signed RPM directory
                (0, the default, waits for Enter)
  --help        show this help

This runs directly on thinkcentre. It prepares the private workspace, builds
linux-api-headers, then rebuilds the ordered set one package at a time. Each
package stops at the signing handoff: sign on rog, copy the RPM back, press
Enter, and the chain continues. Re-running resumes from the state file.
EOF
}

die() {
    local message="$*"
    printf '\n[STOP] %s\n' "$message" >&2
    if [[ -n "${LOG_FILE:-}" && -f "${LOG_FILE:-}" ]]; then
        printf '[STOP] log: %s\n' "$LOG_FILE" >&2
    fi
    printf '[STOP] state: %s\n' "$STATE_FILE" >&2
    printf '[STOP] nothing was deleted; rerun run.sh to resume\n' >&2
    exit 1
}

log_info() { printf '[INFO] %s\n' "$*" >&2; }
log_ok() { printf '[OK] %s\n' "$*" >&2; }
log_warn() { printf '[WARN] %s\n' "$*" >&2; }
log_step() { printf '\n==> %s\n' "$*" >&2; }

run_quiet() {
    local log="$1"
    shift
    if ((DRY_RUN)); then
        printf 'DRY-RUN:'
        printf ' %q' "$@"
        printf '\n'
        return 0
    fi
    "$@" >>"$log" 2>&1
}

bootstrap() {
    local phase="$1"
    shift
    local log
    mkdir -p -- "$LOG_DIR"
    log="$LOG_DIR/run-${phase}-$(date +%Y%m%d-%H%M%S).log"
    LOG_FILE="$log"
    log_step "$phase"
    if ((DRY_RUN)); then
        printf 'DRY-RUN: %q --phase %s --apply' "$BOOTSTRAP" "$phase"
        printf ' %q' "$@"
        printf '\n'
        return 0
    fi
    if ! env "MQL_SESSION_ROOT=$SESSION_ROOT" \
        "MQL_EXT_MNT=$EXT_MNT" \
        "MQL_PRIVATE_DIR=$PRIVATE_DIR" \
        "MQL_WORK_DIR=$WORK_DIR" \
        "MQL_CHECKOUT=$CHECKOUT_DIR" \
        "MQL_LOCK_FILE=$LOCK_FILE" \
        "MQL_CERT_FILE=${MQL_CERT_FILE:-$CERT_DIR/RPM-GPG-KEY-maquilinux}" \
        "MQL_SEED_DIR=$SEED_DIR" \
        "MQL_PRIVATE_ROOTFS=$ROOTFS_DIR" \
        "MQL_PRIVATE_SNAPSHOTS=$SNAPSHOT_DIR" \
        "MQL_PRIVATE_REPO_DEST=$REPO_DEST" \
        "MQL_BOOTSTRAP_LOG_DIR=$LOG_DIR" \
        "MQL_BOOTSTRAP_ORDER=$ORDER_FILE" \
        "$BOOTSTRAP" --phase "$phase" --apply "$@" 2>&1 | tee -a "$log"; then
        die "phase failed: $phase"
    fi
}

stage_spec_file() {
    local package="$1"
    local package_spec="$STAGE_PACKAGES/$package/$package.spec"
    if [[ -f "$package_spec" ]]; then
        printf '%s\n' "$package_spec"
        return 0
    fi
    if [[ -f "$STAGE_SPECS/$package.spec" ]]; then
        printf '%s\n' "$STAGE_SPECS/$package.spec"
        return 0
    fi
    return 1
}

check_inputs() {
    local missing=0 f
    log_step "checking staged inputs"
    [[ -f "$BOOTSTRAP" ]] || { log_warn "missing bootstrap script: $BOOTSTRAP"; missing=1; }
    [[ -f "$ORDER_FILE" ]] || { log_warn "missing order file: $ORDER_FILE"; missing=1; }
    if [[ ! -d "$STAGE_PACKAGES" && ! -d "$STAGE_SPECS" ]]; then
        log_warn "missing SPECS directory: $STAGE_SPECS"
        missing=1
    fi
    [[ -d "$STAGE_SOURCES" ]] || { log_warn "missing SOURCES directory: $STAGE_SOURCES"; missing=1; }
    [[ -f "$TOOLCHAIN_SUMS" ]] || { log_warn "missing toolchain SHA256SUMS: $TOOLCHAIN_SUMS"; missing=1; }
    if [[ -d "$STAGE_SOURCES" ]]; then
        local certs=()
        shopt -s nullglob
        certs=("$STAGE_SOURCES"/$CERT_GLOB)
        shopt -u nullglob
        if ((${#certs[@]} == 0)); then
            log_warn "no pinned certificate matching $STAGE_SOURCES/$CERT_GLOB"
            missing=1
        fi
    fi
    if [[ -f "$ORDER_FILE" ]]; then
        while IFS= read -r f; do
            f="${f%%#*}"
            f="$(printf '%s' "$f" | tr -d '[:space:]')"
            [[ -n "$f" ]] || continue
            stage_spec_file "$f" >/dev/null || { log_warn "missing spec for order entry: $f"; missing=1; }
        done <"$ORDER_FILE"
    fi
    ((missing == 0)) || die "staged inputs are incomplete; stage the tree again"
    log_ok "staged inputs present"
}

check_host() {
    local h
    h="$(hostname -s 2>/dev/null || hostname)"
    [[ "$h" == thinkcentre* ]] || die "run this on thinkcentre.lan, found host '$h'"
    log_ok "host $h"
}

external_device() {
    lsblk -P -no NAME,FSTYPE,LABEL 2>/dev/null \
        | awk -v l="$EXT_LABEL" '
            {
                name = fs = label = ""
                for (i = 1; i <= NF; i++) {
                    split($i, kv, "=")
                    key = kv[1]
                    value = substr($i, length(key) + 2)
                    gsub(/^"|"$/, "", value)
                    if (key == "NAME") name = value
                    else if (key == "FSTYPE") fs = value
                    else if (key == "LABEL") label = value
                }
                if (fs == "ext4" && label == l) { print name; exit }
            }'
}

ensure_external_mount() {
    local dev mounted_at
    if mountpoint -q "$EXT_MNT" 2>/dev/null; then
        log_ok "external disk mounted at $EXT_MNT"
        return 0
    fi
    dev="${MQL_EXT_DEVICE:-}"
    if [[ -z "$dev" ]]; then
        dev="$(external_device)" || true
        [[ -n "$dev" ]] || die "no ext4 disk labelled $EXT_LABEL found; connect the external disk"
        [[ -b "/dev/$dev" ]] || die "device is not a block device: /dev/$dev"
    fi
    mounted_at="$(findmnt -n -o TARGET -S "/dev/$dev" 2>/dev/null | head -n 1 || true)"
    if [[ -n "$mounted_at" && "$mounted_at" != "$EXT_MNT" ]]; then
        die "/dev/$dev is already mounted at $mounted_at; refusing to mount it twice"
    fi
    if ((DRY_RUN)); then
        printf 'DRY-RUN: sudo -n mount -t ext4 /dev/%s %s\n' "$dev" "$EXT_MNT"
        return 0
    fi
    log_step "mounting /dev/$dev at $EXT_MNT"
    sudo -n install -d -m 0755 -- "$EXT_MNT" 2>/dev/null || mkdir -p -- "$EXT_MNT" 2>/dev/null || true
    sudo -n mount -t ext4 "/dev/$dev" "$EXT_MNT" \
        || die "could not mount /dev/$dev at $EXT_MNT; run: sudo mount -t ext4 /dev/$dev $EXT_MNT"
    mountpoint -q "$EXT_MNT" 2>/dev/null || die "mount reported success but $EXT_MNT is not a mountpoint"
    log_ok "external disk mounted at $EXT_MNT"
}

ensure_executable() {
    local path="$1" label="$2"
    [[ -f "$path" ]] || die "$label is missing: $path"
    [[ -x "$path" ]] && return 0
    if ((DRY_RUN)); then
        log_warn "$label is present but not executable (a real run would chmod 755): $path"
        return 0
    fi
    chmod 755 -- "$path" || die "could not restore the executable bit on $label: $path"
    log_info "restored mode 755 on $label: $path"
}

check_workspace() {
    log_step "checking the staged workspace"
    ensure_executable "$CHECKOUT_DIR/mql" "mql"
    [[ -d "$CHECKOUT_DIR/lib" ]] || die "staged workspace has no lib: $CHECKOUT_DIR/lib"
    [[ -f "$CHECKOUT_DIR/lib/common.sh" ]] || die "staged workspace has no lib/common.sh"
    ensure_executable "$CHECKOUT_DIR/scripts/build-spec.sh" "scripts/build-spec.sh"
    ensure_executable "$CHECKOUT_DIR/scripts/install-spec.sh" "scripts/install-spec.sh"
    if [[ ! -d "$CHECKOUT_DIR/SPECS" && ! -d "$CHECKOUT_DIR/packages" ]]; then
        die "staged workspace has no SPECS or packages: $CHECKOUT_DIR"
    fi
    [[ -d "$CHECKOUT_DIR/SOURCES" ]] || die "staged workspace has no SOURCES: $CHECKOUT_DIR/SOURCES"
    [[ -f "$CHECKOUT_DIR/mql.conf" ]] || die "staged workspace has no mql.conf: $CHECKOUT_DIR/mql.conf"
    [[ -f "$CHECKOUT_DIR/mql.local" ]] || die "staged workspace has no mql.local: $CHECKOUT_DIR/mql.local"
    log_ok "staged workspace at $CHECKOUT_DIR"
}

read_state() {
    RUN_PHASE=""
    RUN_PACKAGE=""
    [[ -f "$STATE_FILE" ]] || return 0
    local key value
    while IFS='=' read -r key value; do
        case "$key" in
            phase) RUN_PHASE="$value" ;;
            package) RUN_PACKAGE="$value" ;;
        esac
    done <"$STATE_FILE"
}

write_state() {
    local phase="$1" package="$2"
    if ((DRY_RUN)); then
        printf 'DRY-RUN: state phase=%s package=%s -> %s\n' "$phase" "$package" "$STATE_FILE"
        return 0
    fi
    mkdir -p -- "$(dirname -- "$STATE_FILE")"
    printf 'phase=%s\npackage=%s\nupdated=%s\n' "$phase" "$package" "$(date +%Y-%m-%dT%H:%M:%S)" >"$STATE_FILE"
}

order_entries() {
    local line
    while IFS= read -r line; do
        line="${line%%#*}"
        line="$(printf '%s' "$line" | tr -d '[:space:]')"
        [[ -n "$line" ]] && printf '%s\n' "$line"
    done <"$ORDER_FILE"
    return 0
}

phase_rank() {
    case "$1" in
        "") printf '%s' '-1' ;;
        preflight) printf '0' ;;
        layout) printf '1' ;;
        verify-seed) printf '2' ;;
        archive-copy) printf '3' ;;
        configure) printf '4' ;;
        build-headers) printf '5' ;;
        bootstrap-chain) printf '6' ;;
        *) printf '9' ;;
    esac
}

past_phase() {
    local current="$1" candidate="$2"
    (( $(phase_rank "$candidate") <= $(phase_rank "$current") ))
}

run_setup_phases() {
    local phase
    for phase in preflight layout verify-seed archive-copy configure build-headers; do
        if past_phase "$RUN_PHASE" "$phase"; then
            log_info "skip $phase: already done"
            continue
        fi
        bootstrap "$phase"
        write_state "$phase" ""
    done
}

package_rpm_dir() {
    printf '%s/%s\n' "$RPM_STAGE" "$1"
}

spec_name() {
    local spec
    spec="$(stage_spec_file "$1")" || return 1
    sed -n 's/^Name:[[:space:]]*//p' "$spec" | head -n 1 | tr -d ' \t'
}

built_rpm() {
    local package="$1" name
    name="$(spec_name "$package")"
    [[ -n "$name" ]] || return 1
    find "$CHECKOUT_DIR/RPMS" -type f -name "${name}-[0-9]*.rpm" -printf '%T@ %p\n' 2>/dev/null \
        | sort -n | tail -n 1 | cut -d' ' -f2-
}

signed_rpm_in() {
    local dir="$1" package="${2:-}" name candidate
    [[ -d "$dir" ]] || return 1
    if [[ -n "$package" ]]; then
        name="$(spec_name "$package")"
        if [[ -n "$name" ]]; then
            candidate="$(find "$dir" -maxdepth 1 -type f -name "${name}-[0-9]*.rpm" 2>/dev/null | sort | head -n 1)"
            if [[ -n "$candidate" ]]; then
                printf '%s\n' "$candidate"
                return 0
            fi
        fi
    fi
    find "$dir" -maxdepth 1 -type f -name '*.rpm' 2>/dev/null | sort | head -n 1
}

wait_for_signature() {
    local package="$1" dir built deadline rpm
    dir="$(package_rpm_dir "$package")"
    built="$(built_rpm "$package")" || true
    if ((DRY_RUN)); then
        printf 'DRY-RUN: hand off %s for signing\n' "$package"
        printf 'DRY-RUN: signed RPMs go to %s\n' "$dir"
        printf '%s\n' "${built:-$dir}"
        return 0
    fi
    mkdir -p -- "$dir"
    printf '\n' >&2
    printf '+----------------------------------------------------------------+\n' >&2
    printf '| SIGNING HANDOFF: %s\n' "$package" >&2
    printf '+----------------------------------------------------------------+\n' >&2
    if [[ -n "$built" ]]; then
        printf 'Built RPM:\n  %s\n' "$built" >&2
        printf 'sha256:    %s\n' "$(sha256sum -- "$built" | cut -d' ' -f1)" >&2
    fi
    printf 'Handoff:   %s/HANDOFF.txt\n' "$LOG_DIR" >&2
    printf '\nOn rog:\n' >&2
    printf '  1. copy the RPM over and sign it\n' >&2
    printf '  2. ./scripts/sign-preview-rpms.sh <automation-subkey-fingerprint>\n' >&2
    printf '  3. copy every signed RPM back into:\n     %s/\n' "$dir" >&2
    printf '\nVerification uses the pinned certificate and native rpmkeys; an\n' >&2
    printf 'unsigned or foreign-signed RPM is refused.\n' >&2
    if ((PROMPT_TIMEOUT > 0)); then
        log_info "waiting up to ${PROMPT_TIMEOUT}s for a signed RPM in $dir"
        deadline=$((SECONDS + PROMPT_TIMEOUT))
        while ((SECONDS < deadline)); do
            rpm="$(signed_rpm_in "$dir" "$package")" || true
            [[ -n "$rpm" ]] && { log_ok "found $(basename -- "$rpm")"; printf '%s\n' "$rpm"; return 0; }
            sleep "$SIGN_WAIT_POLL"
        done
        return 1
    fi
    read -r -p "Press Enter once the signed RPM is in $dir (Ctrl-C to stop): " _ || return 1
    signed_rpm_in "$dir" "$package"
}

install_signed_package() {
    local package="$1" dir rpm
    dir="$(package_rpm_dir "$package")"
    log_step "install signed $package"
    if ! rpm="$(wait_for_signature "$package")"; then
        die "no signed RPM provided for $package"
    fi
    [[ -n "$rpm" ]] || die "signed RPM directory is empty: $dir"
    bootstrap install-signed --rpm-dir "$dir"
}

headers_installed() {
    local root="$ROOTFS_DIR/base"
    [[ ! -d "$ROOTFS_DIR/merged" ]] || root="$ROOTFS_DIR/merged"
    if command -v rpm >/dev/null 2>&1; then
        rpm --root "$root" -q linux-api-headers >/dev/null 2>&1
        return $?
    fi
    [[ -x "$root/usr/bin/rpm" ]] || return 1
    sudo -n chroot "$root" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin \
        rpm -q linux-api-headers >/dev/null 2>&1
}

run_chain_loop() {
    local started built
    if ((DRY_RUN)); then
        printf 'DRY-RUN: %q --phase bootstrap-chain --next --apply\n' "$BOOTSTRAP"
        return 0
    fi
    while true; do
        started="$(date +%s)"
        bootstrap bootstrap-chain --next
        built="$(rpm_newer_than "$started")"
        if [[ -z "$built" ]]; then
            log_ok "no further package is buildable; the ordered chain is finished"
            return 0
        fi
        log_ok "built $(basename -- "$built")"
        CHAIN_PACKAGE="$(spec_for_rpm "$built")" || CHAIN_PACKAGE=""
        [[ -n "$CHAIN_PACKAGE" ]] || die "cannot map built RPM to an ordered spec: $built"
        write_state "bootstrap-chain" "$CHAIN_PACKAGE"
        install_signed_package "$CHAIN_PACKAGE"
        write_state "bootstrap-chain" ""
    done
}

rpm_newer_than() {
    local since="$1"
    find "$CHECKOUT_DIR/RPMS" -type f -name '*.rpm' -newermt "@$since" -print 2>/dev/null \
        | sort | tail -n 1
}

CHAIN_PACKAGE=""

is_order_entry() {
    local candidate="$1" entry
    while IFS= read -r entry; do
        [[ "$entry" == "$candidate" ]] && return 0
    done < <(order_entries)
    return 1
}

spec_for_rpm() {
    local rpm="$1" base name package sub
    base="$(basename -- "$rpm")"
    while IFS= read -r package; do
        stage_spec_file "$package" >/dev/null || continue
        name="$(spec_name "$package")"
        if [[ "$base" == "$name-"[0-9]* ]]; then
            printf '%s\n' "$package"
            return 0
        fi
    done < <(order_entries)
    while IFS= read -r package; do
        stage_spec_file "$package" >/dev/null || continue
        name="$(spec_name "$package")"
        [[ "$base" == "$name-"* ]] || continue
        sub="${base#"$name-"}"
        sub="${sub%%-[0-9]*}"
        is_order_entry "$sub" && continue
        printf '%s\n' "$package"
        return 0
    done < <(order_entries)
    return 1
}


show_status() {
    read_state
    log_step "run state"
    printf '  state file: %s\n' "$STATE_FILE"
    printf '  phase:      %s\n' "${RUN_PHASE:-<not started>}"
    printf '  package:    %s\n' "${RUN_PACKAGE:-<none>}"
    log_step "staged inputs"
    printf '  workspace:  %s\n' "$CHECKOUT_DIR"
    printf '  bootstrap:  %s\n' "$BOOTSTRAP"
    local specs_label="$STAGE_PACKAGES"
    local spec_count="$(find "$STAGE_PACKAGES" -mindepth 2 -maxdepth 2 -name '*.spec' 2>/dev/null | wc -l | tr -d ' ')"
    if [[ "$spec_count" -eq 0 && -d "$STAGE_SPECS" ]]; then
        specs_label="$STAGE_SPECS"
        spec_count="$(find "$STAGE_SPECS" -maxdepth 1 -name '*.spec' 2>/dev/null | wc -l | tr -d ' ')"
    fi
    printf '  specs:      %s (%s files)\n' "$specs_label" "$spec_count"
    printf '  sources:    %s\n' "$STAGE_SOURCES"
    log_step "disk usage"
    df -h -- "$WORK_DIR" 2>/dev/null || df -h -- "$SESSION_ROOT" 2>/dev/null || log_warn "cannot read disk usage"
    log_step "next action"
    if [[ -z "$RUN_PHASE" ]]; then
        printf '  run:   %s\n' "$SELF"
    elif [[ "$RUN_PHASE" == bootstrap-chain ]]; then
        printf '  resume: %s\n' "$SELF"
    else
        printf '  run:   %s\n' "$SELF"
    fi
}

parse_args() {
    while (($#)); do
        case "$1" in
            status)
                MODE="status"
                shift
                ;;
            --dry-run|-n)
                DRY_RUN=1
                shift
                ;;
            --sign-wait)
                (($# >= 2)) || die "--sign-wait needs a value"
                PROMPT_TIMEOUT="$2"
                shift 2
                ;;
            --sign-wait=*)
                PROMPT_TIMEOUT="${1#*=}"
                shift
                ;;
            --apply)
                shift
                ;;
            --help|-h)
                usage
                exit 0
                ;;
            *)
                printf 'unknown argument: %s\n' "$1" >&2
                usage >&2
                exit 2
                ;;
        esac
    done
}

main() {
    parse_args "$@"
    if [[ "$MODE" == status ]]; then
        show_status
        return 0
    fi
    if ((DRY_RUN)); then
        log_warn "dry run: nothing will be changed"
    fi
    check_host
    ensure_external_mount
    check_inputs
    check_workspace
    read_state
    run_setup_phases
    if ((DRY_RUN)); then
        if ! headers_installed; then
            printf 'DRY-RUN: hand off linux-api-headers for signing, then install it with install-signed\n'
        fi
    elif ! headers_installed; then
        install_signed_package linux-api-headers
    fi
    write_state bootstrap-chain ""
    run_chain_loop
    if ((DRY_RUN)); then
        log_ok "dry run complete; the plan above is what a real run would execute"
        return 0
    fi
    log_ok "chain complete; every ordered package is built, signed and installed"
}

main "$@"
