#!/usr/bin/env bash
# lib/build.sh - Build RPMs for Maqui Linux
# Phase 1: Wrapper around scripts/build-spec.sh

set -euo pipefail

# Load common library (MQL_PROJECT_ROOT exported by mql)
source "$MQL_PROJECT_ROOT/lib/common.sh"

# Load the architecture table: the default build target follows it
source "$MQL_PROJECT_ROOT/lib/arch.sh"

# build_default_arch
# The architecture a build targets when the spec names none: the first
# architecture of the table.
build_default_arch() {
    local list arch
    list="$(arch_list)"
    arch="${list%%$'\n'*}"
    [[ -n "$arch" ]] || return 1
    arch_canonical "$arch"
}

# Show spec info (placeholder)
show_spec_info() {
    local spec_name="$1"
    local spec_file; spec_file="$(mql_spec_file "$spec_name" "$MQL_PROJECT_ROOT")" || spec_file=""
    
    if [[ ! -f "$spec_file" ]]; then
        log_error "Spec not found: $spec_name"
        exit 1
    fi
    
    log_step "Spec info: $spec_name"
    echo "File: $spec_file"
    echo "Summary: $(grep '^Summary:' "$spec_file" | cut -d: -f2- | sed 's/^[[:space:]]*//' || echo 'N/A')"
    echo "Version: $(grep '^Version:' "$spec_file" | awk '{print $2}' || echo 'N/A')"
    echo "Release: $(grep '^Release:' "$spec_file" | awk '{print $2}' || echo 'N/A')"
    echo "License: $(grep '^License:' "$spec_file" | cut -d: -f2- | sed 's/^[[:space:]]*//' || echo 'N/A')"
    local build_arch
    build_arch="$(grep '^BuildArch:' "$spec_file" | awk '{print $2}' || true)"
    [[ -n "$build_arch" ]] || build_arch="$(build_default_arch)"
    echo "BuildArch: $build_arch"
    echo ""
    echo "Sources:"
    grep '^Source[0-9]*:' "$spec_file" | head -5 || true
}

# Main build function
mql_build() {
    local spec_name=""
    local extra_args=()
    
    # Parse arguments (simple)
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --help|-h)
                local archs
                archs="$(arch_list | tr '\n' '|')"
                echo "Usage: mql build <spec> [--both] [--arch=<arch>]"
                echo "       mql build info <spec>"
                echo "       --arch=<arch>  Target architecture (${archs%|})"
                exit 0
                ;;
            *)
                if [[ -z "$spec_name" ]]; then
                    spec_name="$1"
                else
                    extra_args+=("$1")
                fi
                ;;
        esac
        shift
    done
    
    if [[ -z "$spec_name" ]]; then
        log_error "Missing spec name"
        exit 1
    fi
    
    # Ensure spec exists
    local spec_file; spec_file="$(mql_spec_file "$spec_name" "$MQL_PROJECT_ROOT")" || spec_file=""
    if [[ ! -f "$spec_file" ]]; then
        log_error "Spec not found: $spec_name"
        exit 1
    fi
    
    local -a snapshot_cmd=("$MQL_PROJECT_ROOT/mql" backup snapshot create-upper)
    if (( EUID != 0 )); then
        local sudo_cmd
        sudo_cmd="$(find_sudo)" || {
            log_error "sudo not found; cannot preserve ownership in build snapshots"
            return "$BUILD_BACKUP_FAILURE"
        }
        snapshot_cmd=("$sudo_cmd" -n env "MQL_ROOTFS=$MQL_ROOTFS"
            "MQL_SNAPSHOT_DIR=${MQL_SNAPSHOT_DIR:-}" "${snapshot_cmd[@]}")
    fi

    if ! "${snapshot_cmd[@]}" "pre-$spec_name"; then
        log_error "Pre-build snapshot failed; build not started: $spec_name"
        return "$BUILD_BACKUP_FAILURE"
    fi

    log_step "Building $spec_name"

    # Run build-spec.sh with all arguments
    local build_status=0
    "$MQL_PROJECT_ROOT/scripts/build-spec.sh" "$spec_name" "${extra_args[@]}" || build_status=$?

    if ! "${snapshot_cmd[@]}" "post-$spec_name"; then
        log_error "Post-build snapshot failed; any built RPMs were retained: $spec_name"
        return "$BUILD_BACKUP_FAILURE"
    fi
    if (( build_status == BUILD_BACKUP_FAILURE )); then
        return 1
    fi
    return "$build_status"
}

# mql_install - Install RPM into chroot
# Delegates to scripts/install-spec.sh
mql_install() {
    local spec_name="${1:-}"
    local extra_args=()
    
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --help|-h)
                local archs
                archs="$(arch_list | tr '\n' '|')"
                echo "Usage: mql install <spec> [--both] [--arch=<arch>]"
                echo "       --arch=<arch>  Target architecture (${archs%|})"
                exit 0
                ;;
            *)
                if [[ -z "$spec_name" ]]; then
                    spec_name="$1"
                else
                    extra_args+=("$1")
                fi
                ;;
        esac
        shift
    done
    
    if [[ -z "$spec_name" ]]; then
        log_error "Missing spec name"
        exit 1
    fi
    
    local spec_file; spec_file="$(mql_spec_file "$spec_name" "$MQL_PROJECT_ROOT")" || spec_file=""
    if [[ ! -f "$spec_file" ]]; then
        log_error "Spec not found: $spec_name"
        exit 1
    fi
    
    log_step "Installing $spec_name into chroot"
    "$MQL_PROJECT_ROOT/scripts/install-spec.sh" "$spec_name" "${extra_args[@]}"
}