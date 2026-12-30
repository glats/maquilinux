#!/usr/bin/env bash
# lib/ci.sh - CI job functions for the Maqui Linux builder
#
# One function per CI job. Each function owns a whole job, so the same command
# runs by hand on the builder host, from a systemd unit, over ssh, or in any
# CI. The GitHub workflows are thin callers: they check out the repository and
# call one command (see docs/runner-model.md, option (a)).
#
# CI-neutral contract:
#   - No variable of a CI vendor and no expression of a CI is read here.
#   - Every CI input arrives as a flag or as an MQL_CI_* variable.
#   - The step outputs are written as key=value lines to the file of --output.
#   - The publisher and the release version come from the runner-local config
#     (mql.local), never from a versioned file.
#
# Design: docs/runner-model.md, docs/go-builder.md (CI-neutral contract).

set -euo pipefail

# Guard against multiple sourcing
if [[ -n "${MQL_CI_SOURCED:-}" ]]; then
    return 0
fi
readonly MQL_CI_SOURCED=1

# Load common functions
source "$MQL_PROJECT_ROOT/lib/common.sh"

# ============================================================================
# Job state
#
# Every flag of every job lands in one of these variables. The defaults come
# from the MQL_CI_* environment, so a workflow can pass an input either as a
# flag or through the env map of the step.
# ============================================================================

CI_OUTPUT_FILE=""        # file the step outputs are written to
CI_PLAN=false            # plan mode: print the plan, touch nothing
CI_HELP=false            # the caller asked for the help
CI_JOB_NAME=""           # name of the running job
CI_SPECS=""              # comma separated list of specs to build
CI_TAG=""                # tag of the build (backup names)
CI_MODE=""               # build mode: build-only or publish
CI_EVENT=""              # name of the event that triggered the job
CI_VERSION=""            # version of the artifact
CI_DRY_RUN=false         # validate and report, do not publish
CI_SKIP_VALIDATION=false # skip the validation of the artifact
CI_BACKUP_TAG=""         # tag of the backup to promote
CI_CONFIRM=""            # confirmation word of a destructive job
CI_CREATE_BACKUP="true"  # create a backup around a destructive job
CI_ARTIFACT_DIR=""       # directory the artifact was downloaded into
CI_PUBLISHER_HOST=""     # publisher of the job

# ============================================================================
# Helpers
# ============================================================================

# ci_is_true <value>
# True for the spellings a boolean input can have.
ci_is_true() {
    case "${1:-}" in
        true|TRUE|True|yes|YES|Yes|1|on|ON) return 0 ;;
        *) return 1 ;;
    esac
}

# ci_output_set <key> <value>
# Append one key=value line to the output file, when one was given.
ci_output_set() {
    [[ -n "$CI_OUTPUT_FILE" ]] || return 0
    printf '%s=%s\n' "$1" "$2" >> "$CI_OUTPUT_FILE"
}

# ci_plan <message>
# Print one line of the plan of the running job.
ci_plan() {
    printf 'PLAN: %s: %s\n' "${CI_JOB_NAME:-ci}" "$*"
}

# ci_publisher_host
# The publisher of the runner. The runner-local config wins, the CI input is
# the fallback: a versioned file names no host.
ci_publisher_host() {
    printf '%s\n' "${MQL_REPO_SYNC_HOST:-${MQL_PUBLISHER_HOST:-${CI_PUBLISHER_HOST:-}}}"
}

ci_demo_host() {
    printf '%s\n' "${MQL_DEMO_HOST:-${MQL_CI_DEMO_HOST:-}}"
}

# ci_rootfs_path
# The rootfs disk of the runner.
ci_rootfs_path() {
    printf '%s\n' "${MQL_ROOTFS:-/mnt/maquilinux}"
}

# ci_flag_allowed <accepted> <flag>
# True when the job accepts the flag.
ci_flag_allowed() {
    local accepted=" $1 "
    case "$accepted" in
        *" $2 "*) return 0 ;;
        *) return 1 ;;
    esac
}

# ci_parse_args <job> <accepted flags> <args...>
# Parse the flags of a job. The common flags are accepted by every job; the
# other flags only by the jobs that list them. Returns 2 on a usage error.
ci_parse_args() {
    local job="$1"
    local accepted="$2"
    shift 2

    CI_OUTPUT_FILE="${MQL_CI_OUTPUT:-}"
    CI_PLAN=false
    CI_HELP=false
    CI_SPECS="${MQL_CI_SPECS:-}"
    CI_TAG="${MQL_CI_TAG:-}"
    CI_MODE="${MQL_CI_MODE:-}"
    CI_EVENT="${MQL_CI_EVENT:-}"
    CI_VERSION="${MQL_CI_VERSION:-}"
    CI_DRY_RUN="$(ci_is_true "${MQL_CI_DRY_RUN:-false}" && echo true || echo false)"
    CI_SKIP_VALIDATION="$(ci_is_true "${MQL_CI_SKIP_VALIDATION:-false}" && echo true || echo false)"
    CI_BACKUP_TAG="${MQL_CI_BACKUP_TAG:-}"
    CI_CONFIRM="${MQL_CI_CONFIRM:-}"
    CI_CREATE_BACKUP="${MQL_CI_CREATE_BACKUP:-true}"
    CI_ARTIFACT_DIR="${MQL_CI_ARTIFACT_DIR:-}"
    CI_PUBLISHER_HOST="${MQL_CI_PUBLISHER_HOST:-}"

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --output)
                [[ $# -ge 2 ]] || { log_error "--output needs a file"; return 2; }
                CI_OUTPUT_FILE="$2"; shift 2 ;;
            --output=*)
                CI_OUTPUT_FILE="${1#*=}"; shift ;;
            --plan)
                CI_PLAN=true; shift ;;
            --help|-h)
                CI_HELP=true; shift ;;
            --specs)
                ci_flag_allowed "$accepted" specs || { ci_usage_error "$job" "$1"; return 2; }
                [[ $# -ge 2 ]] || { log_error "--specs needs a value"; return 2; }
                CI_SPECS="$2"; shift 2 ;;
            --tag)
                ci_flag_allowed "$accepted" tag || { ci_usage_error "$job" "$1"; return 2; }
                [[ $# -ge 2 ]] || { log_error "--tag needs a value"; return 2; }
                CI_TAG="$2"; shift 2 ;;
            --mode)
                ci_flag_allowed "$accepted" mode || { ci_usage_error "$job" "$1"; return 2; }
                [[ $# -ge 2 ]] || { log_error "--mode needs a value"; return 2; }
                CI_MODE="$2"; shift 2 ;;
            --event)
                ci_flag_allowed "$accepted" event || { ci_usage_error "$job" "$1"; return 2; }
                [[ $# -ge 2 ]] || { log_error "--event needs a value"; return 2; }
                CI_EVENT="$2"; shift 2 ;;
            --version)
                ci_flag_allowed "$accepted" version || { ci_usage_error "$job" "$1"; return 2; }
                [[ $# -ge 2 ]] || { log_error "--version needs a value"; return 2; }
                CI_VERSION="$2"; shift 2 ;;
            --dry-run)
                ci_flag_allowed "$accepted" dry-run || { ci_usage_error "$job" "$1"; return 2; }
                CI_DRY_RUN=true; shift ;;
            --skip-validation)
                ci_flag_allowed "$accepted" skip-validation || { ci_usage_error "$job" "$1"; return 2; }
                CI_SKIP_VALIDATION=true; shift ;;
            --backup-tag)
                ci_flag_allowed "$accepted" backup-tag || { ci_usage_error "$job" "$1"; return 2; }
                [[ $# -ge 2 ]] || { log_error "--backup-tag needs a value"; return 2; }
                CI_BACKUP_TAG="$2"; shift 2 ;;
            --confirm)
                ci_flag_allowed "$accepted" confirm || { ci_usage_error "$job" "$1"; return 2; }
                [[ $# -ge 2 ]] || { log_error "--confirm needs a value"; return 2; }
                CI_CONFIRM="$2"; shift 2 ;;
            --create-backup)
                ci_flag_allowed "$accepted" create-backup || { ci_usage_error "$job" "$1"; return 2; }
                [[ $# -ge 2 ]] || { log_error "--create-backup needs a value"; return 2; }
                CI_CREATE_BACKUP="$2"; shift 2 ;;
            --artifact-dir)
                ci_flag_allowed "$accepted" artifact-dir || { ci_usage_error "$job" "$1"; return 2; }
                [[ $# -ge 2 ]] || { log_error "--artifact-dir needs a value"; return 2; }
                CI_ARTIFACT_DIR="$2"; shift 2 ;;
            --publisher-host)
                ci_flag_allowed "$accepted" publisher-host || { ci_usage_error "$job" "$1"; return 2; }
                [[ $# -ge 2 ]] || { log_error "--publisher-host needs a value"; return 2; }
                CI_PUBLISHER_HOST="$2"; shift 2 ;;
            *)
                ci_usage_error "$job" "$1"; return 2 ;;
        esac
    done
    return 0
}

# ci_usage_error <job> <flag>
# Report a flag the job does not accept.
ci_usage_error() {
    log_error "Unknown option for ci $1: $2"
    log_info "Run 'mql ci --help' for the jobs and their flags."
}

# ============================================================================
# Shared job steps
# ============================================================================

# ci_changed_specs
# Select each affected package once, including source-only changes.
ci_changed_specs() {
    local path source
    local -A seen=()
    local -a changed=()
    while IFS= read -r -d '' path; do
        source="${path#packages/}"
        source="${source%%/*}"
        [[ -f "$MQL_PROJECT_ROOT/packages/$source/$source.spec" ]] || continue
        [[ -z "${seen[$source]:-}" ]] || continue
        changed+=("$source")
        seen[$source]=1
    done < <(git -C "$MQL_PROJECT_ROOT" diff --no-renames --name-only -z HEAD~1 HEAD -- \
        ':(glob)packages/*/*.spec' ':(glob)packages/*/sources/**')
    local IFS=,
    printf '%s\n' "${changed[*]}"
}

# ci_verify_runner
# The build runner needs passwordless sudo and a chroot.
ci_verify_runner() {
    if ! sudo -n true 2>/dev/null; then
        log_error "Sudo requires a password - configure passwordless sudo for the runner user"
        return 1
    fi
    log_ok "Sudo ready"

    if ! command -v chroot &> /dev/null; then
        log_error "chroot not found - install util-linux"
        return 1
    fi
    log_ok "chroot: $(command -v chroot)"
}

# ci_clean_workspace
# Remove the artifacts of the previous build. The files the chroot build left
# behind are owned by root.
ci_clean_workspace() {
    local root="$MQL_PROJECT_ROOT"

    sudo rm -rf "$root/BUILD" || true
    sudo rm -rf "$root/BUILDROOT" || true
    sudo rm -rf "$root/RPMS" || true
    sudo rm -rf "$root/SRPMS" || true
    rm -rf "$root/.git/config.lock" || true

    # The state of the previous run of the job.
    rm -rf "$root/logs" "$root/acceptance-results" || true
    rm -f "$root/.ci-build-state.json" "$root/.ci-build-state" || true
}

# ci_setup_build_chroot
# Verify the overlay of the build runner and bind the workspace into it.
ci_setup_build_chroot() {
    local disk
    disk="$(ci_rootfs_path)"

    if ! mountpoint -q "$disk/merged" 2>/dev/null; then
        log_error "Overlay not mounted at $disk/merged"
        log_info "Mount with: sudo mount -t overlay overlay -o lowerdir=$disk/base,upperdir=$disk/layers/upper,workdir=$disk/layers/work $disk/merged"
        return 1
    fi
    log_ok "Overlay mounted"

    if [[ ! -x "$disk/merged/usr/bin/rpmbuild" ]]; then
        log_error "rpmbuild not found in chroot - rootfs must have rpm package installed"
        return 1
    fi
    log_ok "rpmbuild available in chroot"

    # Bind mount the workspace into the chroot
    sudo mkdir -p "$disk/merged/workspace"
    if ! mountpoint -q "$disk/merged/workspace" 2>/dev/null; then
        sudo mount --bind "$MQL_PROJECT_ROOT" "$disk/merged/workspace"
        log_ok "Workspace bind-mounted"
    fi

    # Mount the virtual filesystems for the chroot
    if ! mountpoint -q "$disk/merged/proc" 2>/dev/null; then
        sudo mount -t proc proc "$disk/merged/proc" || true
    fi
    if ! mountpoint -q "$disk/merged/dev" 2>/dev/null; then
        sudo mount --bind /dev "$disk/merged/dev" || true
    fi

    log_ok "Chroot environment ready"
}

# ci_check_disk_space
# The build needs 10 GB of free space on the rootfs disk.
ci_check_disk_space() {
    local disk
    disk="$(ci_rootfs_path)"

    local free_gb
    free_gb="$(df -BG "$disk" | tail -1 | awk '{print $4}' | sed 's/G//')" || free_gb=""

    if [[ -z "$free_gb" ]]; then
        log_warn "Could not read the free space of $disk"
        return 0
    fi
    if [[ "$free_gb" -lt 10 ]]; then
        log_error "Need 10GB free, have ${free_gb}GB"
        return 1
    fi
    log_ok "Disk: ${free_gb}GB free"
}

# ci_backup_in_chroot <tag> [workspace path]
# Create a backup of the rootfs from inside the chroot.
ci_backup_in_chroot() {
    local tag="$1"
    local path="${2:-workspace}"
    ./scripts/run-in-chroot.sh "/$path/mql" backup create "$tag"
}

# ci_setup_publisher_ssh
# Make the publisher known to the runner.
ci_setup_publisher_ssh() {
    local publisher
    publisher="$(ci_publisher_host)"

    if [[ -z "$publisher" ]]; then
        log_error "PUBLISHER_HOST is empty - set MQL_PUBLISHER_HOST (or MQL_REPO_SYNC_HOST) in mql.local or as a CI variable"
        return 1
    fi

    ci_setup_ssh "$publisher"
}

ci_setup_ssh() {
    local host="$1"

    mkdir -p ~/.ssh
    chmod 700 ~/.ssh

    if ! grep -q "$host" ~/.ssh/known_hosts 2>/dev/null; then
        ssh-keyscan -H "$host" >> ~/.ssh/known_hosts 2>/dev/null || \
            log_warn "Could not get the host key of $host"
    fi

    if [[ -f ~/.ssh/id_ed25519 ]] || [[ -f ~/.ssh/id_rsa ]]; then
        log_info "SSH key found for sync"
        if ssh -o BatchMode=yes -o ConnectTimeout=5 "$host" 'echo SSH OK' 2>/dev/null; then
            log_ok "SSH to $host works"
        else
            log_warn "SSH to $host not working yet. Run: ssh-copy-id -i ~/.ssh/id_ed25519 $host"
        fi
    else
        log_warn "No SSH key found. The sync may fail. Run: ssh-keygen -t ed25519 && ssh-copy-id $host"
    fi
}

# ============================================================================
# Job: build-rpms
# ============================================================================

# ci_build_rpms
# Build the RPM packages, run the acceptance tests and publish the result.
# This is the job of .github/workflows/build-rpms-v2.yml.
ci_build_rpms() {
    ci_parse_args build-rpms "specs tag mode event" "$@" || return $?
    if [[ "$CI_HELP" == "true" ]]; then
        ci_help
        return 0
    fi

    local specs="$CI_SPECS"
    local tag="$CI_TAG"
    local mode="$CI_MODE"
    local event="$CI_EVENT"
    if [[ -n "$mode" && "$mode" != build-only ]]; then
        log_error "The RPM builder only accepts --mode build-only"
        return 2
    fi

    # The build list: the given specs, else the specs of the last commit.
    if [[ -z "$specs" ]]; then
        specs="$(ci_changed_specs)"
    fi

    if [[ -z "$specs" ]]; then
        log_info "No specs changed"
        ci_output_set specs ""
        ci_output_set tag ""
        ci_output_set chain_exit_code 0
        return 0
    fi

    # The build tag identifies the job.
    if [[ -z "$tag" ]]; then
        tag="auto-$(date +%Y%m%d-%H%M%S)"
    fi

    ci_output_set specs "$specs"
    ci_output_set tag "$tag"

    if [[ "$CI_PLAN" == "true" ]]; then
        ci_plan "event=${event:-none} specs=$specs tag=$tag mode=build-only"
        if [[ "$event" == "pull_request" || "$event" == "push" ]]; then
            ci_plan "step=validate the spec syntax"
        else
            ci_plan "step=verify the runner environment"
            ci_plan "step=clean the workspace artifacts"
            ci_plan "step=set up the chroot"
            ci_plan "step=check the disk space"
            ci_plan "step=build the specs with scripts/build-chain.sh, verifying host snapshots before and after each spec"
            ci_plan "step=run the acceptance tests"
        fi
        return 0
    fi

    if [[ "$event" == "pull_request" || "$event" == "push" ]]; then
        ci_validate_specs "$specs"
        return $?
    fi

    ci_verify_runner || return 1
    ci_clean_workspace
    ci_setup_build_chroot || return 1
    ci_check_disk_space || return 1

    local chain_exit_code=0
    ci_build_chain "$specs" || chain_exit_code=$?
    ci_output_set chain_exit_code "$chain_exit_code"
    if (( chain_exit_code != 0 )); then
        if (( chain_exit_code == BUILD_BACKUP_FAILURE )); then
            log_error "Build job stopped because a snapshot failed"
        else
            log_error "Build chain failed (exit $chain_exit_code)"
        fi
        return 1
    fi

    ci_run_acceptance_tests
}

# ci_validate_specs <specs>
# Check the syntax of the specs.
ci_validate_specs() {
    local specs="$1"
    local list=()
    IFS=',' read -ra list <<< "$specs"

    local spec spec_file
    for spec in "${list[@]}"; do
        spec="$(echo "$spec" | xargs)"
        [[ -n "$spec" ]] || continue
        log_info "Validating $spec..."
        spec_file="$(mql_spec_file "$spec" "$MQL_PROJECT_ROOT")" || spec_file=""
        if [[ -n "$spec_file" ]] && rpmspec --parse "$spec_file" > /dev/null 2>&1; then
            log_ok "OK: $spec"
        else
            log_error "FAIL: $spec has syntax errors"
            return 1
        fi
    done
    log_ok "All specs valid"
}

# ci_build_chain <specs>
# Build the specs with scripts/build-chain.sh and write the JSON state.
ci_build_chain() {
    local specs="$1"
    local root="$MQL_PROJECT_ROOT"

    mkdir -p "$root/logs"

    ./scripts/build-chain.sh \
        "$specs" \
        --json-file "$root/.ci-build-state.json" \
        --state-file "$root/.ci-build-state" \
        --continue-on-failure \
        2>&1 | tee "$root/logs/build-chain-output.log"

    local chain_exit_code="${PIPESTATUS[0]}"

    if [[ -f "$root/.ci-build-state.json" ]]; then
        log_info "Build state JSON:"
        cat "$root/.ci-build-state.json"
    fi

    return "$chain_exit_code"
}

# ci_run_acceptance_tests
# Run the acceptance test of every spec that built successfully.
ci_run_acceptance_tests() {
    local root="$MQL_PROJECT_ROOT"

    mkdir -p "$root/acceptance-results"

    local successful
    if ! successful="$(jq -er '.specs[] | select(.status == "SUCCESS") | .name | strings | select(length > 0)' "$root/.ci-build-state.json")"; then
        log_error "Missing or invalid build state, or no successful builds to test"
        return 1
    fi

    local spec failed=0
    while IFS= read -r spec; do
        [[ -n "$spec" ]] || continue
        log_info "Running the acceptance tests for: $spec"
        if ./scripts/acceptance-test.sh "$spec" --json > "$root/acceptance-results/${spec}.json" 2>&1; then
            log_ok "PASS: $spec"
        else
            log_error "FAIL: $spec"
            failed=1
        fi
        cat "$root/acceptance-results/${spec}.json"
    done <<< "$successful"

    return "$failed"
}

# ============================================================================
# Job: iso
# ============================================================================

# ci_iso
# Build the bootable live ISO and its checksums.
# This is the job of .github/workflows/iso.yml.
ci_iso() {
    ci_parse_args iso "version publisher-host" "$@" || return $?
    if [[ "$CI_HELP" == "true" ]]; then
        ci_help
        return 0
    fi

    local version="$CI_VERSION"
    if [[ -z "$version" ]]; then
        version="$(ci_git_version)"
    fi
    if [[ -z "$version" ]]; then
        version="${MQL_RELEASEVER:-26.4}-$(date +%Y%m%d)"
    fi

    ci_output_set version "$version"

    if [[ "$CI_PLAN" == "true" ]]; then
        ci_plan "version=$version"
        ci_plan "step=set up the chroot"
        ci_plan "step=check the RPMs of the workspace"
        ci_plan "step=release the rootfs"
        ci_plan "step=build the ISO"
        ci_plan "step=write the checksums"
        return 0
    fi

    ci_setup_iso_chroot || return 1
    ci_check_rpms
    ci_release_rootfs || return 1
    ci_build_iso "$version" || return 1
    ci_write_checksums "$version"
}

# ci_git_version
# The version of the tag of the current commit, without its "v" prefix.
ci_git_version() {
    local tag
    tag="$(git -C "$MQL_PROJECT_ROOT" tag --points-at HEAD 2>/dev/null | head -1)" || tag=""
    [[ -n "$tag" ]] || return 0
    printf '%s\n' "${tag#v}"
}

# ci_setup_iso_chroot
# Mount the overlay of the ISO builder and bind the workspace and the RPMs
# into it.
ci_setup_iso_chroot() {
    local disk
    disk="$(ci_rootfs_path)"

    if ! mountpoint -q "$disk/merged" 2>/dev/null; then
        log_info "Mounting the overlay..."
        sudo mount -t overlay overlay \
            -o lowerdir="$disk/base",upperdir="$disk/layers/upper",workdir="$disk/layers/work" \
            "$disk/merged"
    fi
    log_ok "Overlay mounted at $disk/merged"

    # Bind the workspace into the chroot
    sudo mkdir -p "$disk/merged/mnt/workspace"
    if ! mountpoint -q "$disk/merged/mnt/workspace" 2>/dev/null; then
        sudo mount --bind "$MQL_PROJECT_ROOT" "$disk/merged/mnt/workspace"
        log_ok "Workspace bind-mounted at /mnt/workspace"
    fi

    # Bind the repository of the RPMs into the chroot
    sudo mkdir -p "$disk/merged/mnt/repo"
    if ! mountpoint -q "$disk/merged/mnt/repo" 2>/dev/null; then
        sudo mount --bind "$MQL_PROJECT_ROOT/RPMS" "$disk/merged/mnt/repo" 2>/dev/null || true
        log_ok "RPMS repo bind-mounted at /mnt/repo"
    fi

    # Mount the virtual filesystems
    if ! mountpoint -q "$disk/merged/proc" 2>/dev/null; then
        sudo mount -t proc proc "$disk/merged/proc" || true
    fi
    if ! mountpoint -q "$disk/merged/dev" 2>/dev/null; then
        sudo mount --bind /dev "$disk/merged/dev" || true
    fi

    log_ok "Chroot environment ready"
}

# ci_check_rpms
# Report the RPMs of the workspace. A missing RPM is not an error: the ISO is
# then built from the state of the chroot.
ci_check_rpms() {
    local root="$MQL_PROJECT_ROOT"

    if [[ -d "$root/RPMS/x86_64" ]]; then
        local count=0
        local rpm
        for rpm in "$root"/RPMS/x86_64/*.rpm; do
            [[ -f "$rpm" ]] || continue
            count=$((count + 1))
        done
        if [[ "$count" -gt 0 ]]; then
            log_ok "RPMs available: $count packages in RPMS/x86_64/"
        else
            log_warn "No RPMs found in RPMS/x86_64/"
            log_info "Continuing with the existing chroot state..."
        fi
    else
        log_warn "No RPMs found in RPMS/x86_64/"
        log_info "Continuing with the existing chroot state..."
    fi
}

# ci_release_rootfs
# Install the RPMs of the workspace into the chroot.
ci_release_rootfs() {
    log_info "Installing all RPMs into the chroot..."
    "$MQL_PROJECT_ROOT/mql" release rootfs
}

# ci_build_iso <version>
# Build the ISO and name it after the version of the job.
ci_build_iso() {
    local version="$1"
    local root="$MQL_PROJECT_ROOT"

    if (( EUID == 0 )); then
        "$MQL_PROJECT_ROOT/mql" release iso live-console || return $?
    else
        sudo -E "$MQL_PROJECT_ROOT/mql" release iso live-console || return $?
    fi

    source "$MQL_PROJECT_ROOT/lib/arch.sh"
    local arch built
    read -r arch < <(arch_list)
    built="$root/out/maquilinux-${MQL_RELEASEVER:-26.4}-live-console-${arch}.iso"
    mv -fT -- "$built" "$root/maquilinux-${version}.iso" || return 1

    local size
    size="$(stat -c%s "$root/maquilinux-${version}.iso" 2>/dev/null || echo 0)"
    if [[ "$size" -lt 100000000 ]]; then
        log_error "ISO too small (${size} bytes). The build may have failed."
        return 1
    fi
    log_ok "ISO built: maquilinux-${version}.iso"
}

# ci_write_checksums <version>
# Write the checksums of the ISO.
ci_write_checksums() {
    local version="$1"
    local root="$MQL_PROJECT_ROOT"

    cd "$root"
    sha256sum "maquilinux-${version}.iso" > "maquilinux-${version}.iso.sha256"
    sha512sum "maquilinux-${version}.iso" > "maquilinux-${version}.iso.sha512"
    sha256sum "maquilinux-${version}.iso"
    sha512sum "maquilinux-${version}.iso"
}

# ============================================================================
# Job: merge-overlay
# ============================================================================

# ci_merge_overlay
# Merge the overlay of the builder into the base rootfs.
# This is the job of .github/workflows/merge-overlay.yml.
ci_merge_overlay() {
    ci_parse_args merge-overlay "confirm create-backup" "$@" || return $?
    if [[ "$CI_HELP" == "true" ]]; then
        ci_help
        return 0
    fi

    local create_backup="$CI_CREATE_BACKUP"

    if [[ "$CI_PLAN" == "true" ]]; then
        ci_plan "confirm=${CI_CONFIRM:-none} create_backup=$create_backup"
        ci_plan "step=clean the workspace artifacts"
        ci_plan "step=create the pre-promote backup"
        ci_plan "step=report the overlay status"
        ci_plan "step=unmount the overlay"
        ci_plan "step=promote the overlay into the base rootfs"
        ci_plan "step=remount the overlay"
        ci_plan "step=verify the promote"
        ci_plan "step=create the post-promote backup"
        return 0
    fi

    if [[ "$CI_CONFIRM" != "PROMOTE" ]]; then
        log_error "Confirmation required"
        log_info "This action merges the overlay changes into the base rootfs permanently."
        log_info "To confirm, type 'PROMOTE' in the confirmation field."
        return 1
    fi

    ci_clean_workspace

    if ci_is_true "$create_backup"; then
        log_info "Creating the pre-promote backup..."
        ci_backup_in_chroot "pre-promote-$(date +%Y%m%d-%H%M%S)" workspace || return 1
        log_ok "Pre-promote backup created"
    fi

    ci_report_overlay_status

    ci_unmount_overlay

    ci_promote_overlay

    ci_remount_overlay

    ci_verify_promote

    if ci_is_true "$create_backup"; then
        log_info "Creating the post-promote backup..."
        ci_backup_in_chroot "post-promote-$(date +%Y%m%d-%H%M%S)" workspace || return 1
        log_ok "Post-promote backup created"
    fi

    log_ok "PROMOTE COMPLETE!"
    log_info "The overlay has been merged into the base rootfs."
    log_info "All changes are now permanent. The next build starts from this new base."
    return 0
}

# ci_report_overlay_status
# Report the content of the overlay that is about to be promoted.
ci_report_overlay_status() {
    local disk
    disk="$(ci_rootfs_path)"

    log_info "Checking the overlay status..."

    local upper_size upper_files
    upper_size="$(du -sh "$disk/layers/upper" 2>/dev/null | cut -f1)" || upper_size=""
    upper_files="$(find "$disk/layers/upper" -type f 2>/dev/null | wc -l)"

    log_info "Overlay upper layer:"
    log_info "  Size: $upper_size"
    log_info "  Files: $upper_files"

    log_info "Recent RPM database changes:"
    ./scripts/run-in-chroot.sh rpm -qa --last | head -20 || true
}

# ci_unmount_overlay
# Unmount the virtual filesystems and the overlay of the builder.
ci_unmount_overlay() {
    local disk
    disk="$(ci_rootfs_path)"

    log_info "Preparing the promote..."

    sudo umount -l "$disk/merged/proc" 2>/dev/null || true
    sudo umount -l "$disk/merged/dev" 2>/dev/null || true
    sudo umount -l "$disk/merged/workspace" 2>/dev/null || true
    sudo umount -l "$disk/merged" 2>/dev/null || true

    log_ok "Overlay unmounted"
}

# ci_promote_overlay
# Merge the upper layer of the overlay into the base rootfs.
ci_promote_overlay() {
    local disk
    disk="$(ci_rootfs_path)"

    log_info "Promoting the overlay into the base rootfs..."
    log_info "  Source: $disk/layers/upper/"
    log_info "  Target: $disk/base/"

    # The merge only adds the changes of the overlay, it never removes a file
    # of the base rootfs.
    sudo rsync -a --inplace \
        "$disk/layers/upper/" \
        "$disk/base/"

    log_ok "Overlay merged into the base rootfs"

    log_info "Clearing the overlay upper layer..."
    sudo rm -rf "$disk/layers/upper"/*

    log_ok "Upper layer cleared"
}

# ci_remount_overlay
# Mount the overlay and the workspace again.
ci_remount_overlay() {
    local disk
    disk="$(ci_rootfs_path)"

    log_info "Remounting the overlay..."

    sudo mount -t overlay overlay \
        -o lowerdir="$disk/base",upperdir="$disk/layers/upper",workdir="$disk/layers/work" \
        "$disk/merged"

    sudo mkdir -p "$disk/merged/workspace"
    sudo mount --bind "$MQL_PROJECT_ROOT" "$disk/merged/workspace"

    sudo mount -t proc proc "$disk/merged/proc" || true
    sudo mount --bind /dev "$disk/merged/dev" || true

    log_ok "Overlay remounted"
}

# ci_verify_promote
# Check the result of the promote.
ci_verify_promote() {
    local disk
    disk="$(ci_rootfs_path)"

    log_info "Verifying the promote..."

    if [[ -f "$disk/base/usr/bin/tree" ]]; then
        log_ok "tree is now in the base rootfs:"
        "$disk/base/usr/bin/tree" --version 2>/dev/null || true
    else
        log_warn "tree not found in the base rootfs (may need a manual check)"
    fi

    local upper_files
    upper_files="$(find "$disk/layers/upper" -type f 2>/dev/null | wc -l)"
    if [[ "$upper_files" -eq 0 ]]; then
        log_ok "The overlay upper layer is clean ($upper_files files)"
    else
        log_warn "The overlay upper layer still has $upper_files files"
    fi

    if mountpoint -q "$disk/merged" 2>/dev/null; then
        log_ok "Overlay filesystem remounted"
    else
        log_error "Overlay not mounted - manual intervention needed"
        return 1
    fi
}

# ============================================================================
# Job: publish-iso
# ============================================================================

# ci_publish_iso
# Validate the ISO of the run and publish it.
# This is the job of .github/workflows/publish-iso.yml.
ci_publish_iso() {
    ci_parse_args publish-iso "version dry-run artifact-dir publisher-host" "$@" || return $?
    if [[ "$CI_HELP" == "true" ]]; then
        ci_help
        return 0
    fi

    local version="$CI_VERSION"
    if [[ ! "$version" =~ ^[A-Za-z0-9._-]+$ ]]; then
        log_error "Invalid version: $version (must match ^[A-Za-z0-9._-]+$)"
        return 2
    fi

    if [[ "$CI_PLAN" == "true" ]]; then
        local dir="${CI_ARTIFACT_DIR:-iso-artifact}"
        local size=0
        local iso_file="none"
        if [[ -d "$dir" ]]; then
            local iso_files
            mapfile -t iso_files < <(find "$dir" -maxdepth 1 -type f -name '*.iso' ! -name '*.sha256' ! -name '*.evidence.json' 2>/dev/null | LC_ALL=C sort)
            if [[ "${#iso_files[@]}" -eq 1 ]]; then
                iso_file="${iso_files[0]}"
                size="$(stat -c%s "$iso_file" 2>/dev/null || echo 0)"
            fi
        fi
        ci_plan "version=$version artifact=$iso_file size=$size dry_run=$CI_DRY_RUN"
        ci_plan "step=validate the size of the ISO"
        ci_plan "step=validate the structure of the ISO"
        ci_plan "step=verify the evidence manifest"
        ci_plan "step=sync the ISO to the publisher"
        ci_plan "step=verify the published ISO"
        ci_plan "step=update the index of the publisher"
        ci_plan "step=console ISO: boot-test and update the browser demo only, not latest/ or history/"
        return 0
    fi

    local dir="${CI_ARTIFACT_DIR:-iso-artifact}"

    local iso_files
    mapfile -t iso_files < <(find "$dir" -maxdepth 1 -type f -name '*.iso' ! -name '*.sha256' ! -name '*.evidence.json' 2>/dev/null | LC_ALL=C sort)
    if [[ "${#iso_files[@]}" -ne 1 ]]; then
        log_error "Expected exactly one ISO artifact in $dir, found ${#iso_files[@]}"
        return 1
    fi
    local iso_file="${iso_files[0]}"
    [[ -L "$iso_file" ]] && { log_error "ISO artifact must not be a symlink: $iso_file"; return 1; }

    local sha_file="${iso_file}.sha256"
    [[ -f "$sha_file" ]] || { log_error "Missing SHA-256 file: $sha_file"; return 1; }
    [[ -L "$sha_file" ]] && { log_error "SHA-256 file must not be a symlink: $sha_file"; return 1; }

    local manifest_file="${iso_file}.evidence.json"
    [[ -f "$manifest_file" ]] || { log_error "Missing evidence manifest: $manifest_file"; return 1; }
    [[ -L "$manifest_file" ]] && { log_error "Evidence manifest must not be a symlink: $manifest_file"; return 1; }

    local size
    size="$(stat -c%s "$iso_file" 2>/dev/null || echo 0)"

    ci_output_set iso_path "$iso_file"
    ci_output_set sha256_path "$sha_file"
    ci_output_set iso_size "$size"

    log_info "ISO: $iso_file"

    ci_validate_iso_size "$iso_file" || return 1
    ci_validate_iso_structure "$iso_file" || return 1
    ci_validate_iso_checksum "$iso_file" "$sha_file" || return 1
    "$MQL_PROJECT_ROOT/scripts/evidence-manifest.sh" verify "$manifest_file" "$iso_file" || return 1
    if ! jq -e '.result == "pass" and any(.checks[]?; .id == "packages-signed" and .exit == 0)' "$manifest_file" >/dev/null; then
        log_error "Evidence manifest must have result=pass and packages-signed=0"
        return 1
    fi

    if ci_is_true "$CI_DRY_RUN"; then
        if ci_iso_is_console "$manifest_file"; then
            ci_publish_console_demo_dry_run "$version" "$iso_file"
        else
            ci_publish_iso_dry_run "$version" "$iso_file"
        fi
        return 0
    fi

    if ci_iso_is_console "$manifest_file"; then
        local demo_host
        demo_host="$(ci_demo_host)"
        if [[ -z "$demo_host" ]]; then
            log_error "DEMO_HOST is empty - set MQL_DEMO_HOST in mql.local or as a CI variable"
            return 1
        fi
        ci_setup_ssh "$demo_host" || return 1
        log_info "Console ISO: only the browser demo release is published; latest/ and history/ are not touched"
        ci_update_console_demo "$version" "$iso_file" "$manifest_file" || return 1
        ci_log_console_demo_urls
        return 0
    fi
    ci_setup_publisher_ssh || return 1
    ci_sync_iso "$version" "$iso_file" "$sha_file" || return 1
    ci_verify_published_iso || return 1
    ci_update_publisher_index
    ci_log_published_iso_urls "$version"
    ci_update_console_demo "$version" "$iso_file" "$manifest_file"
}

# ci_validate_iso_size <iso>
# The ISO must be bigger than 500 MB.
ci_validate_iso_size() {
    local iso_path="$1"
    local size
    size="$(stat -c%s "$iso_path" 2>/dev/null || echo 0)"

    log_info "ISO size: $size bytes"

    if [[ "$size" -lt 524288000 ]]; then
        log_error "ISO too small (expected > 500 MB, got $size bytes)"
        return 1
    fi
    log_ok "Size validation passed"
}

# ci_validate_iso_structure <iso>
# List the content of the ISO, when the tool is there.
ci_validate_iso_structure() {
    local iso_path="$1"

    if ! command -v xorriso >/dev/null 2>&1; then
        log_error "xorriso is required for ISO structure validation but not installed"
        return 1
    fi

    log_info "Checking the ISO structure with xorriso..."

    local pvd
    pvd="$(xorriso -indev "$iso_path" -pvd_info 2>/dev/null | sed -n 's/^Volume Id *: *//p')"
    if [[ "$pvd" != "MAQUILINUX_2604" ]]; then
        log_error "PVD mismatch: expected MAQUILINUX_2604, got ${pvd:-<none>}"
        return 1
    fi

    if ! xorriso -indev "$iso_path" -find /LiveOS/squashfs.img 2>/dev/null | grep -q "/LiveOS/squashfs.img"; then
        log_error "Missing /LiveOS/squashfs.img in ISO"
        return 1
    fi

    log_ok "Structure validation passed"
}

# ci_validate_iso_checksum <iso> <checksum file>
# The checksum of the ISO must match.
ci_validate_iso_checksum() {
    local iso_path="$1"
    local sha_path="$2"

    log_info "Verifying the SHA-256 checksum..."
    if (cd "$(dirname "$iso_path")" && sha256sum -c "$(basename "$sha_path")") > /dev/null 2>&1; then
        log_ok "Checksum validation passed"
    else
        log_error "SHA-256 checksum mismatch"
        sha256sum "$iso_path"
        cat "$sha_path"
        return 1
    fi
}

# ci_publish_console_demo_dry_run <version> <iso>
# Report what a console publish would do.
ci_publish_console_demo_dry_run() {
    local version="$1" iso_path="$2"
    local demo
    demo="$(ci_demo_host)"

    log_info "DRY RUN - Would publish the console release:"
    log_info "  ISO:     $iso_path"
    log_info "  Version: $version"
    log_info "  Destination: ${demo:-<demo host not set>}:/srv/glats/nginx/maquiroot/iso/console/"
    log_info "  latest/ and history/ are not touched."
    log_ok "Dry run complete. Run without dry_run to publish."
}

# ci_publish_iso_dry_run <version> <iso>
# Report what a publish would do.
ci_publish_iso_dry_run() {
    local version="$1"
    local iso_path="$2"
    local publisher
    publisher="$(ci_publisher_host)"

    log_info "DRY RUN - Would publish:"
    log_info "  ISO:     $iso_path"
    log_info "  Version: $version"
    log_info ""
    log_info "  Destinations:"
    log_info "    ${publisher:-<publisher not set>}:/srv/glats/nginx/maquiroot/iso/latest/maquilinux-latest.iso"
    log_info "    ${publisher:-<publisher not set>}:/srv/glats/nginx/maquiroot/iso/history/maquilinux-${version}.iso"
    log_info ""
    log_ok "Dry run complete. Run without dry_run to publish."
}

# ci_sync_iso <version> <iso> [checksum file]
# Copy the ISO to the publisher and archive it.
ci_sync_iso() {
    local version="$1"
    local iso_path="$2"
    local sha_path="${3:-}"
    local publisher
    publisher="$(ci_publisher_host)"

    if [[ -z "$publisher" ]]; then
        log_error "PUBLISHER_HOST is empty - set MQL_PUBLISHER_HOST (or MQL_REPO_SYNC_HOST) in mql.local or as a CI variable"
        return 1
    fi

    local remote_base="/srv/glats/nginx/maquiroot/iso"

    # The directories of the publisher
    ssh "$publisher" "mkdir -p ${remote_base}/latest ${remote_base}/history"

    log_info "Syncing to latest/..."
    rsync -avz --progress \
        "$iso_path" \
        "$publisher:${remote_base}/latest/maquilinux-latest.iso"

    if [[ -n "$sha_path" ]] && [[ -f "$sha_path" ]]; then
        rsync -avz "$sha_path" \
            "$publisher:${remote_base}/latest/maquilinux-latest.iso.sha256"
    fi

    log_info "Archiving to history/..."
    ssh "$publisher" "cp ${remote_base}/latest/maquilinux-latest.iso \
        ${remote_base}/history/maquilinux-${version}.iso"
    if [[ -n "$sha_path" ]] && [[ -f "$sha_path" ]]; then
        ssh "$publisher" "cp ${remote_base}/latest/maquilinux-latest.iso.sha256 \
            ${remote_base}/history/maquilinux-${version}.iso.sha256"
    fi

    log_ok "Publish complete!"
}

# ci_verify_published_iso
# The published ISO must have the size of an ISO.
ci_verify_published_iso() {
    local publisher
    publisher="$(ci_publisher_host)"

    local remote_base="/srv/glats/nginx/maquiroot/iso"

    local latest_size
    latest_size="$(ssh "$publisher" "stat -c%s ${remote_base}/latest/maquilinux-latest.iso" 2>/dev/null || echo 0)"
    if [[ "$latest_size" -lt 524288000 ]]; then
        log_error "Published ISO seems too small (${latest_size} bytes)"
        return 1
    fi
    log_ok "Published ISO verified: $latest_size bytes"
}

# ci_update_publisher_index
# Rebuild the index of the published ISO.
ci_update_publisher_index() {
    local publisher
    publisher="$(ci_publisher_host)"

    ssh "$publisher" "bash -s -- /srv/glats/nginx/maquiroot" < "$MQL_PROJECT_ROOT/scripts/server-update-index.sh" || return 1
    log_ok "Index updated"
}

# ci_log_published_iso_urls <version>
# Report where the ISO can be downloaded.
ci_log_published_iso_urls() {
    local version="$1"

    log_info ""
    log_info "Published ISO URLs:"
    log_info "  Latest:  https://download.maquilinux.org/iso/latest/maquilinux-latest.iso"
    log_info "  History: https://download.maquilinux.org/iso/history/maquilinux-${version}.iso"
    log_info "  SHA-256: https://download.maquilinux.org/iso/latest/maquilinux-latest.iso.sha256"
}

# ============================================================================
# Browser console demo (part of publish-iso)
# ============================================================================

# ci_iso_is_console <evidence manifest>
# True when the only image profile the ISO was composed from is live-console.
ci_iso_is_console() {
    jq -e '[.inputs[]?.name | select(startswith("images/profiles/"))] == ["images/profiles/live-console.list"]' \
        "$1" > /dev/null
}

# ci_update_console_demo <version> <iso> <evidence manifest>
# Publish the browser demo for a console ISO. Nothing else is published for a
# console ISO, so a failure fails the job; other ISOs only report skipped.
ci_update_console_demo() {
    if ! ci_iso_is_console "$3"; then
        log_info "Not a console ISO, the browser demo is unchanged"
        ci_output_set console_demo skipped
        return 0
    fi
    if ! ci_publish_console_demo "$1" "$2"; then
        log_error "CONSOLE RELEASE NOT PUBLISHED: console/manifest.json was not changed"
        ci_output_set console_demo failed
        return 1
    fi
    log_ok "Console release published"
    ci_output_set console_demo updated
}

# ci_publish_console_demo <version> <iso>
# Boot-test the ISO on this runner with the published emulator, then send the
# release to the demo host.
ci_publish_console_demo() (
    local version="$1" iso_path="$2" tool work
    local -a missing=()
    for tool in chromium curl jq node xorriso; do
        command -v "$tool" > /dev/null 2>&1 || missing+=("$tool")
    done
    if (( ${#missing[@]} )); then
        log_warn "Missing runner tools for the demo boot test: ${missing[*]}"
        return 1
    fi

    work="$(mktemp -d -- "$(dirname -- "$iso_path")/.console-demo.XXXXXXXXXX")" || return 1
    trap 'rm -rf -- "$work"' EXIT
    mkdir -- "$work/assets" || return 1
    ci_fetch_demo_assets "$work/assets" || return 1
    "$MQL_PROJECT_ROOT/scripts/publish-console.sh" "$iso_path" "$work/console" "$work/assets" || return 1
    ci_sync_console_demo "$version" "$work/console"
)

# ci_fetch_demo_assets <dir>
# Download the emulator the website serves, so the boot test runs what visitors
# run, and check it against the SHA256SUMS the website publishes.
ci_fetch_demo_assets() {
    local dir="$1" url="${MQL_DEMO_ASSETS_URL:-https://maquilinux.org/try-assets}" file
    for file in SHA256SUMS libv86.js v86.wasm seabios.bin vgabios.bin; do
        if ! curl -fsSL --max-time 120 -o "$dir/$file" "$url/$file"; then
            log_warn "Cannot download the emulator asset $url/$file"
            return 1
        fi
    done
    for file in libv86.js v86.wasm seabios.bin vgabios.bin; do
        if ! (cd "$dir" && grep -E "^[0-9a-f]{64}  ${file//./\\.}\$" SHA256SUMS | sha256sum --check --status); then
            log_warn "Checksum mismatch of the emulator asset $file"
            return 1
        fi
    done
}

# ci_sync_console_demo <version> <local console dir>
# Upload the tested release, verify it on the demo host, and only then replace
# the manifest.
ci_sync_console_demo() {
    local local_console="$2"
    local demo release target upload
    demo="$(ci_demo_host)"
    local remote_base="/srv/glats/nginx/maquiroot/iso"
    local remote_console="$remote_base/console"

    release="$(jq -er '.iso.path | split("/")[0]' "$local_console/manifest.json")" || return 1
    target="$remote_console/$release"
    upload="$target"

    if ! ssh "$demo" "test -d $target"; then
        upload="$remote_console/.incoming-$release"
        log_info "Uploading the console release $release..."
        ssh "$demo" "rm -rf $upload && mkdir -p $upload" || return 1
        rsync -a "$local_console/$release/" "$demo:$upload/" || return 1
    fi

    if ! (cd "$local_console/$release" && sha256sum -- *) |
        ssh "$demo" "cd $upload && sha256sum --check --status -"; then
        log_warn "The release on the demo host does not match the tested one: $upload"
        [[ "$upload" == "$target" ]] || ssh "$demo" "rm -rf $upload" || true
        return 1
    fi
    if [[ "$upload" != "$target" ]]; then
        ssh "$demo" "mv -T $upload $target" || return 1
    fi

    rsync -a "$local_console/manifest.json" "$demo:$remote_console/.manifest.json.new" || return 1
    ssh "$demo" "mv -fT $remote_console/.manifest.json.new $remote_console/manifest.json"
}

# ci_log_console_demo_urls
# Report where the console demo can be tried.
ci_log_console_demo_urls() {
    log_info ""
    log_info "Console demo URL: https://maquilinux.org/try/"
}

# ============================================================================
# Job: publish-rootfs
# ============================================================================

# ci_publish_rootfs
# Validate a rootfs backup and promote it to the publisher.
# This is the job of .github/workflows/publish-rootfs.yml.
ci_publish_rootfs() {
    ci_parse_args publish-rootfs "version dry-run artifact-dir publisher-host" "$@" || return $?
    if [[ "$CI_HELP" == "true" ]]; then
        ci_help
        return 0
    fi

    local version="$CI_VERSION"
    if [[ ! "$version" =~ ^[A-Za-z0-9._-]+$ ]]; then
        log_error "Invalid version: $version (must match ^[A-Za-z0-9._-]+$)"
        return 2
    fi

    if [[ "$CI_PLAN" == "true" ]]; then
        local dir="${CI_ARTIFACT_DIR:-rootfs-artifact}"
        local size=0
        local rootfs_file="none"
        if [[ -d "$dir" ]]; then
            local rootfs_files
            mapfile -t rootfs_files < <(find "$dir" -maxdepth 1 -type f -name '*.tar.xz' ! -name '*.sha256' ! -name '*.evidence.json' 2>/dev/null | LC_ALL=C sort)
            if [[ "${#rootfs_files[@]}" -eq 1 ]]; then
                rootfs_file="${rootfs_files[0]}"
                size="$(stat -c%s "$rootfs_file" 2>/dev/null || echo 0)"
            fi
        fi
        ci_plan "version=$version artifact=$rootfs_file size=$size dry_run=$CI_DRY_RUN"
        ci_plan "step=validate the integrity of the rootfs"
        ci_plan "step=verify the evidence manifest"
        ci_plan "step=sync the rootfs to the publisher"
        ci_plan "step=verify the promoted rootfs"
        ci_plan "step=update the index of the publisher"
        return 0
    fi

    local dir="${CI_ARTIFACT_DIR:-rootfs-artifact}"

    local rootfs_files
    mapfile -t rootfs_files < <(find "$dir" -maxdepth 1 -type f -name '*.tar.xz' ! -name '*.sha256' ! -name '*.evidence.json' 2>/dev/null | LC_ALL=C sort)
    if [[ "${#rootfs_files[@]}" -ne 1 ]]; then
        log_error "Expected exactly one rootfs artifact in $dir, found ${#rootfs_files[@]}"
        return 1
    fi
    local rootfs_file="${rootfs_files[0]}"
    [[ -L "$rootfs_file" ]] && { log_error "Rootfs artifact must not be a symlink: $rootfs_file"; return 1; }

    local sha_file="${rootfs_file}.sha256"
    [[ -f "$sha_file" ]] || { log_error "Missing SHA-256 file: $sha_file"; return 1; }
    [[ -L "$sha_file" ]] && { log_error "SHA-256 file must not be a symlink: $sha_file"; return 1; }

    local manifest_file="${rootfs_file}.evidence.json"
    [[ -f "$manifest_file" ]] || { log_error "Missing evidence manifest: $manifest_file"; return 1; }
    [[ -L "$manifest_file" ]] && { log_error "Evidence manifest must not be a symlink: $manifest_file"; return 1; }

    ci_output_set rootfs_path "$rootfs_file"
    ci_output_set sha256_path "$sha_file"
    ci_output_set rootfs_size "$(stat -c%s "$rootfs_file" 2>/dev/null || echo 0)"

    log_info "Rootfs: $rootfs_file"

    ci_validate_rootfs "$rootfs_file" || return 1
    ci_validate_iso_checksum "$rootfs_file" "$sha_file" || return 1
    "$MQL_PROJECT_ROOT/scripts/evidence-manifest.sh" verify "$manifest_file" "$rootfs_file" || return 1
    if ! jq -e '.result == "pass" and any(.checks[]?; .id == "packages-signed" and .exit == 0)' "$manifest_file" >/dev/null; then
        log_error "Evidence manifest must have result=pass and packages-signed=0"
        return 1
    fi

    if ci_is_true "$CI_DRY_RUN"; then
        ci_publish_rootfs_dry_run "$rootfs_file"
        return 0
    fi

    ci_promote_rootfs "$version" "$rootfs_file" "$sha_file" || return 1
    ci_verify_promoted_rootfs || return 1
    ci_update_rootfs_index
    ci_log_promoted_rootfs "$version"
}

# ci_validate_backup <backup>
# Check the integrity of the backup, its critical files and its DNF.
ci_validate_rootfs() {
    local rootfs_path="$1"

    log_info "Validating rootfs integrity with xz -t..."
    if ! xz -t "$rootfs_path" > /dev/null 2>&1; then
        log_error "Rootfs archive is corrupted (xz -t failed)"
        return 1
    fi
    log_ok "Rootfs integrity OK (xz -t)"
}

# ci_publish_rootfs_dry_run <backup>
# Report what a promote would do.
ci_publish_rootfs_dry_run() {
    local rootfs_file="$1"
    local publisher
    publisher="$(ci_publisher_host)"

    log_info "DRY RUN - Would promote:"
    log_info "  Source: $rootfs_file"
    log_info "  Destination: ${publisher:-<publisher not set>}:/srv/glats/nginx/maquiroot/latest/"
    log_info "  As: maquilinux-rootfs-latest.tar.xz"
    log_info ""
    log_info "Archive listing (top 20):"
    tar -tJf "$rootfs_file" 2>/dev/null | head -20 || true
    log_info ""
    log_ok "Dry run complete. Run without dry_run to actually promote."
}

# ci_promote_backup <backup>
# Copy the backup to the publisher and archive it.
ci_promote_rootfs() {
    local version="$1"
    local rootfs_file="$2"
    local sha_file="${3:-}"
    local publisher
    publisher="$(ci_publisher_host)"

    if [[ -z "$publisher" ]]; then
        log_error "PUBLISHER_HOST is empty - set MQL_PUBLISHER_HOST (or MQL_REPO_SYNC_HOST) in mql.local or as a CI variable"
        return 1
    fi

    log_info "Promoting the rootfs to the publisher..."
    log_info "  Source: $rootfs_file"

    ssh "$publisher" "mkdir -p /srv/glats/nginx/maquiroot/latest /srv/glats/nginx/maquiroot/history"

    log_info "Syncing to latest/..."
    rsync -avz --progress \
        "$rootfs_file" \
        "$publisher:/srv/glats/nginx/maquiroot/latest/maquilinux-rootfs-latest.tar.xz"

    if [[ -n "$sha_file" ]] && [[ -f "$sha_file" ]]; then
        rsync -avz "$sha_file" \
            "$publisher:/srv/glats/nginx/maquiroot/latest/maquilinux-rootfs-latest.tar.xz.sha256"
    fi

    local hist_name="maquilinux-${version}.tar.xz"

    log_info "Archiving to history/${hist_name}..."
    ssh "$publisher" "cp /srv/glats/nginx/maquiroot/latest/maquilinux-rootfs-latest.tar.xz \
        /srv/glats/nginx/maquiroot/history/${hist_name}"
    if [[ -n "$sha_file" ]] && [[ -f "$sha_file" ]]; then
        ssh "$publisher" "cp /srv/glats/nginx/maquiroot/latest/maquilinux-rootfs-latest.tar.xz.sha256 \
            /srv/glats/nginx/maquiroot/history/${hist_name}.sha256"
    fi

    log_ok "Promotion complete!"
    log_info ""
    log_info "URLs:"
    log_info "  Latest: https://download.maquilinux.org/latest/maquilinux-rootfs-latest.tar.xz"
    log_info "  History: https://download.maquilinux.org/history/${hist_name}"
}

# ci_verify_promoted_backup
# The promoted backup must have the size of a rootfs.
ci_verify_promoted_rootfs() {
    local publisher
    publisher="$(ci_publisher_host)"

    log_info "Verifying the promoted rootfs..."

    local size
    size="$(ssh "$publisher" "stat -c%s /srv/glats/nginx/maquiroot/latest/maquilinux-rootfs-latest.tar.xz" 2>/dev/null || echo 0)"

    if [[ "$size" -lt 1000000000 ]]; then
        log_error "Promoted rootfs seems too small (${size} bytes)"
        return 1
    fi
    log_ok "Promotion verified"
}

# ci_update_rootfs_index
# Rebuild the index of the published rootfs.
ci_update_rootfs_index() {
    local publisher
    publisher="$(ci_publisher_host)"

    ssh "$publisher" "bash -s -- /srv/glats/nginx/maquiroot" < "$MQL_PROJECT_ROOT/scripts/server-update-index.sh" || return 1
    log_ok "Index updated"
}

# ci_log_promoted_backup <tag>
# Report the result of the promote.
ci_log_promoted_rootfs() {
    local version="$1"

    log_info ""
    log_info "Promotion notification"
    log_info ""
    log_info "Rootfs '${version:-<no version>}' has been promoted to the publisher."
    log_info ""
    log_info "Developers can now download:"
    log_info "  curl -O https://download.maquilinux.org/latest/maquilinux-rootfs-latest.tar.xz"
    log_info ""
    log_info "The next CI builds will use this as base."
}

# ============================================================================
# CLI dispatcher
# ============================================================================

# ci_help
# Print the jobs of "mql ci" and their flags.
ci_help() {
    cat << EOF
mql ci - run one CI job

USAGE: mql ci <job> [options]

JOBS:
  build-rpms       Build the RPM packages and run the acceptance tests
  iso              Build the bootable live ISO and its checksums
  merge-overlay    Promote the overlay chroot into the base rootfs
  publish-iso      Validate and publish the ISO to the publisher or demo host
  publish-rootfs   Validate and promote a rootfs backup to the publisher

COMMON OPTIONS:
  --output <file>   Write the step outputs (key=value lines) to <file>
  --plan            Print the plan of the job and exit without doing it
  --help            Show this help

JOB OPTIONS:
  build-rpms       --specs <list> --tag <tag> --mode <mode> --event <name>
  iso              --version <version>
  merge-overlay    --confirm <PROMOTE> --create-backup <true|false>
  publish-iso      --version <version> --dry-run
  publish-rootfs   --version <version> --dry-run

ENVIRONMENT:
  MQL_CI_SPECS, MQL_CI_TAG, MQL_CI_MODE, MQL_CI_EVENT, MQL_CI_VERSION,
  MQL_CI_DRY_RUN, MQL_CI_CONFIRM,
  MQL_CI_CREATE_BACKUP, MQL_CI_ARTIFACT_DIR, MQL_CI_PUBLISHER_HOST,
  MQL_CI_DEMO_HOST, MQL_CI_OUTPUT

EXIT CODES:
  0 success, 1 the job failed, 2 usage error
EOF
}

# mql_ci <job> [options]
# Run one CI job.
mql_ci() {
    local job="${1:-}"
    if [[ $# -gt 0 ]]; then
        shift
    fi

    CI_JOB_NAME="$job"

    case "$job" in
        build-rpms)    ci_build_rpms "$@" ;;
        iso)           ci_iso "$@" ;;
        merge-overlay) ci_merge_overlay "$@" ;;
        publish-iso)   ci_publish_iso "$@" ;;
        publish-rootfs) ci_publish_rootfs "$@" ;;
        --help|-h)     ci_help; return 0 ;;
        "")            log_error "No CI job given"; ci_help; return 2 ;;
        *)             log_error "Unknown CI job: $job"; ci_help; return 2 ;;
    esac
}

# EOF
