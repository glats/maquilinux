#!/usr/bin/env bash
# lib/repo.sh - Repository management for Maqui Linux

set -euo pipefail

# Guard against multiple sourcing
if [[ -n "${MQL_REPO_SOURCED:-}" ]]; then
    return 0
fi
readonly MQL_REPO_SOURCED=1

# Load common functions
source "$MQL_PROJECT_ROOT/lib/common.sh"

# Load the architecture table: the repositories of the project follow it
source "$MQL_PROJECT_ROOT/lib/arch.sh"

# ============================================================================
# Repo Functions
# ============================================================================

# mql_repo_update [arch]
# Regenerate the repository metadata of the architectures of the table.
# arch: one architecture of lib/arch.sh, "all" or "both" (default: all)
mql_repo_update() {
    local arch="${1:-all}"

    check_repo_deps

    local rpms_dir="$MQL_PROJECT_ROOT/RPMS"

    # The repository directory of an architecture comes from the table:
    # update_arch x86_64 refreshes RPMS/x86_64, update_arch i686 refreshes
    # RPMS/i686. A fork architecture gets its own directory the same way.
    update_arch() {
        local a="$1"
        local name dir
        name="$(arch_repo_dir "$a")" || return 1
        dir="$rpms_dir/$name"
        if [[ ! -d "$dir" ]]; then
            log_warn "RPMS/$name not found — skipping"
            return 0
        fi
        log_step "Updating repo metadata: $dir"
        local groupfile=""
        if [[ -f "$MQL_PROJECT_ROOT/images/comps/comps.xml" ]]; then
            groupfile="--groupfile=$MQL_PROJECT_ROOT/images/comps/comps.xml"
        fi
        createrepo_c --update $groupfile "$dir"
        log_ok "Metadata updated: $name"
    }

    case "$arch" in
        all|both)
            local a
            while IFS= read -r a; do
                [[ -n "$a" ]] || continue
                update_arch "$a"
            done < <(arch_list)
            ;;
        *)
            if ! arch_is_known "$arch" 2>/dev/null; then
                log_error "Unknown architecture: $arch"
                log_info "Known architectures: $(arch_list | tr '\n' ' ')"
                return 1
            fi
            update_arch "$(arch_canonical "$arch")"
            ;;
    esac
}

# mql_repo_list
# Print table of all RPMs with arch column and total count.
mql_repo_list() {
    local rpms_dir="$MQL_PROJECT_ROOT/RPMS"

    if [[ ! -d "$rpms_dir" ]]; then
        log_error "RPMS/ directory not found: $rpms_dir"
        return 1
    fi

    local total=0
    printf "%-50s %s\n" "PACKAGE" "ARCH"
    printf "%-50s %s\n" "$(printf '%0.s-' {1..50})" "--------"

    for arch_dir in "$rpms_dir"/*/; do
        local arch
        arch="$(basename "$arch_dir")"
        [[ "$arch" == "repodata" ]] && continue

        for rpm in "$arch_dir"*.rpm; do
            [[ -f "$rpm" ]] || continue
            printf "%-50s %s\n" "$(basename "$rpm")" "$arch"
            ((total++))
        done
    done

    echo ""
    log_info "Total: $total package(s)"
}

# mql_repo_sync
# Update metadata then rsync to remote repo.
mql_repo_sync() {
    local dest
    dest="$(get_repo_sync_target)"

    if [[ -z "${MQL_REPO_SYNC_HOST:-}" && -z "${MQL_PUBLISHER_HOST:-}" ]]; then
        log_warn "MQL_REPO_SYNC_HOST / MQL_PUBLISHER_HOST not set — syncing locally: $dest"
    fi

    log_step "Syncing to $dest"

    # Update metadata first
    mql_repo_update

    if [[ ! -d "$MQL_PROJECT_ROOT/RPMS" ]]; then
        log_error "RPMS/ directory not found"
        return 1
    fi

    # Create destination if local path
    if [[ "$dest" != *:* ]]; then
        mkdir -p "$dest"
    fi

    # NOTE: no --delete flag — additive sync only, preserves existing packages on remote
    rsync -avz "$MQL_PROJECT_ROOT/RPMS/" "$dest/"
    log_ok "Sync complete: $dest"
}

# ============================================================================
# CLI Dispatcher
# ============================================================================

mql_repo() {
    local subcmd="${1:-}"
    shift || true

    case "$subcmd" in
        update)
            mql_repo_update "$@"
            ;;
        list)
            mql_repo_list "$@"
            ;;
        sync)
            mql_repo_sync "$@"
            ;;
        --help|-h|"")
            local archs
            archs="$(arch_list | tr '\n' '|')"
            echo "Usage: mql repo {update|list|sync}"
            echo ""
            echo "  update [arch]  Regenerate createrepo_c metadata (${archs%|}|all|both)"
            echo "  list           List all RPMs in RPMS/"
            echo "  sync           Update metadata and rsync to MQL_REPO_DEST"
            return 1
            ;;
        *)
            log_error "Unknown repo subcommand: $subcmd"
            return 1
            ;;
    esac
}

# EOF
