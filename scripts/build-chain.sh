#!/usr/bin/env bash
# build-chain.sh - Build specs with dependency ordering and error handling
#
# Usage:
#   ./build-chain.sh spec1,spec2,spec3,... [options]
#   ./build-chain.sh --all [options]
#
# Options:
#   --all           - Build all specs found in SPECS/ directory
#   --resume        - Resume from last failed spec (requires state file)
#   --state-file    - Specify custom state file (default: .build-chain-state)
#   --skip-failed   - Skip previously failed specs and continue
#   --continue      - Skip specs with existing RPMs (alias for --skip-built)
#   --skip-built    - Skip specs that already have built RPMs
#   --verbose       - Show all build output
#   --dry-run       - Show what would be built without executing
#   --skip-tests    - Skip test/check phase (rpmbuild --nocheck)
#   --heal          - Auto-fix common spec errors and retry on failure
#   --async         - Run build in detached tmux session
#
# Examples:
#   ./build-chain.sh nettle,libgpg-error,libgcrypt,libassuan,gpgme
#   ./build-chain.sh --all --continue
#   ./build-chain.sh nettle,libgpg-error --resume
#   ./build-chain.sh rust --verbose
#   ./build-chain.sh rust --async
#   ./build-chain.sh nettle,libgcrypt --heal

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
SPECS_DIR="$PROJECT_ROOT/SPECS"
DEFAULT_STATE_FILE="$PROJECT_ROOT/.build-chain-state"
LOG_DIR="$PROJECT_ROOT/logs"

# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"
readonly CHAIN_PREREQUISITE_FAILURE=76

# Command line arguments
SPECS_LIST=""
BUILD_ALL=false
RESUME=false
SKIP_FAILED=false
SKIP_BUILT=false
VERBOSE=false
DRY_RUN=false
SKIP_TESTS=false
HEAL_MODE=false
ASYNC_MODE=false
STATE_FILE="$DEFAULT_STATE_FILE"
JSON_MODE=false
JSON_FILE=""
CONTINUE_ON_FAILURE=false
MAX_HEAL_RETRIES=3

# Parse arguments
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --all)
                BUILD_ALL=true
                shift
                ;;
            --resume)
                RESUME=true
                shift
                ;;
            --skip-failed)
                SKIP_FAILED=true
                shift
                ;;
            --continue|--skip-built)
                SKIP_BUILT=true
                shift
                ;;
            --verbose)
                VERBOSE=true
                shift
                ;;
            --dry-run|-n)
                DRY_RUN=true
                shift
                ;;
            --skip-tests|--nocheck)
                SKIP_TESTS=true
                shift
                ;;
            --heal)
                HEAL_MODE=true
                shift
                ;;
            --async)
                ASYNC_MODE=true
                shift
                ;;
            --json)
                JSON_MODE=true
                shift
                ;;
            --json-file)
                JSON_FILE="$2"
                JSON_MODE=true
                shift 2
                ;;
            --continue-on-failure)
                CONTINUE_ON_FAILURE=true
                shift
                ;;
            --state-file)
                STATE_FILE="$2"
                shift 2
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            --*)
                log_error "Unknown option: $1"
                show_help
                exit 1
                ;;
            *)
                SPECS_LIST="$1"
                shift
                ;;
        esac
    done
}

show_help() {
    cat << 'EOF'
build-chain.sh - Build specs in dependency order with error handling

Usage:
  ./build-chain.sh spec1,spec2,spec3,... [options]
  ./build-chain.sh --all [options]

Options:
  --all           Build all specs found in SPECS/ directory
  --resume        Resume from last failed spec (requires state file)
  --skip-failed   Skip previously failed specs and continue
  --continue      Skip specs with existing RPMs (alias: --skip-built)
  --skip-built    Skip specs that already have built RPMs
  --skip-tests    Skip test/check phase for faster builds (rpmbuild --nocheck)
  --state-file    Use custom state file (default: .build-chain-state)
  --verbose       Show all build output (not just summary)
  --dry-run       Show what would be built without executing
  --heal          Auto-fix common spec errors on failure and retry
  --async         Run build in detached tmux session (for long builds like Rust)
  --json          Output structured build results as JSON (implies --continue-on-failure)
  --json-file FILE Output JSON results to FILE instead of stdout
  --continue-on-failure  Continue after ordinary build failures; prerequisite failures stop the chain
  --help, -h      Show this help

Features:
  - Automatic source fetching
  - Install missing BuildRequires from the local x86_64 and noarch repositories
  - Resume capability (--resume)
  - Per-spec log files in logs/
  - State tracking (PENDING/BUILDING/SUCCESS/FAILED/SKIPPED)
  - Auto-heal: fixes missing %files, %doc dirs, C23/GCC15 nullptr (--heal)
  - Async builds via tmux for multi-hour builds (--async)

Examples:
  # Build crypto chain
  ./build-chain.sh nettle,libgpg-error,libgcrypt,libassuan,gpgme

  # Build all specs, skipping already-built ones
  ./build-chain.sh --all --continue

  # Resume after fixing a failed build
  ./build-chain.sh nettle,libgpg-error,libgcrypt,libassuan,gpgme --resume

  # Fast build - skip tests
  ./build-chain.sh nettle,libgpg-error,libgcrypt,libassuan,gpgme --skip-tests

  # Long build with auto-heal
  ./build-chain.sh glibc,gcc --heal

  # Detached async build (Rust takes hours)
  ./build-chain.sh rust --async

State File Format:
  Each line: spec_name|status|timestamp|log_file|duration_s
  Status: PENDING, BUILDING, SUCCESS, FAILED, SKIPPED

JSON Output Format:
  {
    "specs": [
      {"name":"bash","status":"SUCCESS","duration_s":45,"log":"logs/...","arch":"x86_64","rpm_count":3}
    ],
    "summary": {"success":1,"failed":0,"skipped":0,"total":1}
  }
EOF
}

# Collect all spec names from SPECS/ directory
collect_all_specs() {
    local specs=()
    for spec_file in "$SPECS_DIR"/*.spec; do
        [[ -f "$spec_file" ]] || continue
        specs+=("$(basename "$spec_file" .spec)")
    done
    if [[ ${#specs[@]} -eq 0 ]]; then
        log_error "No spec files found in $SPECS_DIR"
        exit 1
    fi
    # Join with commas
    local IFS=','
    echo "${specs[*]}"
}

# Parse comma-separated specs into array
parse_specs() {
    local specs_str="$1"
    IFS=',' read -ra SPECS_ARRAY <<< "$specs_str"
    for i in "${!SPECS_ARRAY[@]}"; do
        SPECS_ARRAY[$i]="$(echo "${SPECS_ARRAY[$i]}" | xargs)"
    done
}

# Verify spec files exist
verify_specs() {
    local missing=()
    for spec in "${SPECS_ARRAY[@]}"; do
        local spec_file="$SPECS_DIR/${spec}.spec"
        if [[ ! -f "$spec_file" ]]; then
            missing+=("$spec")
        fi
    done

    if [[ ${#missing[@]} -gt 0 ]]; then
        log_error "Missing spec files:"
        for spec in "${missing[@]}"; do
            echo "  - $SPECS_DIR/${spec}.spec" >&2
        done
        exit 1
    fi
}

# Check if RPMs already exist for a spec
rpms_exist() {
    local spec="$1"
    local count=0
    for f in "$PROJECT_ROOT/RPMS"/*/${spec}-[0-9]*.rpm; do
        [[ -f "$f" ]] && ((count++)) || true
    done
    [[ $count -gt 0 ]]
}

# Initialize or load state file
init_state() {
    if [[ "$RESUME" == true ]]; then
        if [[ ! -f "$STATE_FILE" ]]; then
            log_warn "No state file found at $STATE_FILE"
            log_info "Starting fresh build..."
        else
            log_info "Resuming from state file: $STATE_FILE"
        fi
    else
        log_info "Creating new state file: $STATE_FILE"
        : > "$STATE_FILE"
        for spec in "${SPECS_ARRAY[@]}"; do
            echo "${spec}|PENDING|$(date -Iseconds)|||" >> "$STATE_FILE"
        done
    fi
}

# Update state for a spec
update_state() {
    local spec="$1"
    local status="$2"
    local log_file="${3:-}"
    local duration="${4:-}"

    local temp_file
    temp_file="$(mktemp)"
    while IFS='|' read -r name old_status timestamp old_log old_duration; do
        if [[ "$name" == "$spec" ]]; then
            echo "${spec}|${status}|$(date -Iseconds)|${log_file}|${duration}" >> "$temp_file"
        else
            echo "${name}|${old_status}|${timestamp}|${old_log}|${old_duration}" >> "$temp_file"
        fi
    done < "$STATE_FILE"
    mv "$temp_file" "$STATE_FILE"
}

# Get current status of a spec
get_spec_status() {
    local spec="$1"
    while IFS='|' read -r name status timestamp log_file; do
        if [[ "$name" == "$spec" ]]; then
            echo "$status"
            return 0
        fi
    done < "$STATE_FILE"
    echo "PENDING"
}

# Check if spec should be skipped
should_skip() {
    local spec="$1"
    local status
    status="$(get_spec_status "$spec")"

    if [[ "$status" == "SUCCESS" ]]; then
        log_info "Skipping $spec (already built successfully)"
        return 0
    fi

    if [[ "$SKIP_BUILT" == true ]] && rpms_exist "$spec"; then
        log_info "Skipping $spec (RPMs already exist)"
        update_state "$spec" "SKIPPED"
        return 0
    fi

    if [[ "$status" == "FAILED" && "$SKIP_FAILED" == true ]]; then
        log_warn "Skipping $spec (previously failed)"
        update_state "$spec" "SKIPPED"
        return 0
    fi

    if [[ "$status" == "FAILED" && "$RESUME" != true ]]; then
        log_error "$spec previously failed. Use --resume to retry or --skip-failed to continue."
        return 0
    fi

    return 1
}

# Fetch sources for a spec
fetch_sources() {
    local spec="$1"

    log_info "Fetching sources for: $spec"

    if [[ "$DRY_RUN" == true ]]; then
        log_info "[DRY-RUN] Would execute: ./scripts/fetch-spec-sources.sh $spec"
        return 0
    fi

    if "$SCRIPT_DIR/fetch-spec-sources.sh" "$spec" > /dev/null 2>&1; then
        log_info "Sources ready for: $spec"
        return 0
    else
        log_error "Failed to fetch sources for: $spec"
        return 1
    fi
}

install_build_requires() {
    local spec_path="/mnt/workspace/SPECS/$1.spec" command
    command="$(cat <<'EOF'
set -eu
export LC_ALL=C
check_requires() { rpmbuild -bd "$spec" --define "_topdir /mnt/workspace"; }
if missing=$(check_requires 2>&1); then
    exit 0
else
    status=$?
fi
printf '%s\n' "$missing" >&2
[ "$status" -eq 11 ] || exit "$status"

set --
tab=$(printf '\t')
while IFS= read -r line; do
    case "$line" in
        "$tab"*' is needed by '*)
            dep=${line#"$tab"}
            dep=${dep% is needed by *}
            case "$dep" in
                ''|*://*|*.rpm) printf 'Invalid BuildRequires: %s\n' "$dep" >&2; exit 1 ;;
            esac
            set -- "$@" "$dep"
            ;;
    esac
done <<EOF_REQUIRES
$missing
EOF_REQUIRES
[ "$#" -gt 0 ] || exit 1

dnf5 --refresh --disable-plugin='*' --repo=maquilinux-local-x86_64 \
    --repo=maquilinux-local-noarch --nogpgcheck \
    --setopt=maquilinux-local-x86_64.gpgcheck=0 \
    --setopt=maquilinux-local-noarch.gpgcheck=0 \
    install -y -- "$@"
check_requires
EOF
)" || return 1
    "$PROJECT_ROOT/mql" chroot --exec "spec='${spec_path//\'/\'\\\'\'}'
$command"
}

# Auto-heal common spec errors and return 0 if something was fixed
heal_spec() {
    local spec="$1"
    local log_file="$2"
    local spec_file="$SPECS_DIR/${spec}.spec"
    local healed=false

    log_info "Analyzing failure for $spec..."

    # Fix 1: Missing files listed in %files section
    local missing_files
    missing_files=$(grep -oP 'File not found: \K.*' "$log_file" 2>/dev/null | head -5 || true)

    if [[ -n "$missing_files" ]]; then
        log_warn "Found missing files in %files:"
        while IFS= read -r file; do
            local pattern
            pattern="$(basename "$file" | sed 's/\./\\./g; s/-/\\-?/g')"
            log_warn "  Removing pattern: *$pattern"
            sed -i "/%{_bindir}\/.*$pattern/d; /%{_libdir}\/.*$pattern/d; /%{_docdir}\/.*$pattern/d" "$spec_file" 2>/dev/null || true
        done <<< "$missing_files"
        healed=true
    fi

    # Fix 2: Document directory not found
    if grep -q "File not found:.*%{_docdir}" "$log_file" 2>/dev/null; then
        log_warn "Document directory issue detected — commenting out %doc %{_docdir} lines"
        sed -i 's/^%doc %{_docdir}/# %doc %{_docdir}/' "$spec_file" 2>/dev/null || true
        healed=true
    fi

    # Fix 3: C23/GCC15 nullptr keyword conflict
    if grep -q "error: expected identifier.*before 'nullptr'" "$log_file" 2>/dev/null; then
        log_warn "C23/GCC15 nullptr conflict detected — adding -std=gnu17"
        if ! grep -q "std=gnu17" "$spec_file"; then
            sed -i '/^%build$/a export CFLAGS="-std=gnu17 ${CFLAGS:-}"' "$spec_file"
        fi
        healed=true
    fi

    if [[ "$healed" == true ]]; then
        log_info "Applied automatic fixes to $spec"
        return 0
    else
        log_error "Cannot auto-heal $spec — needs manual intervention"
        return 1
    fi
}

# Build a single spec (with optional heal loop)
build_spec() {
    local spec="$1"
    local attempt="${2:-1}"
    mkdir -p "$LOG_DIR"
    local log_file="$LOG_DIR/${spec}-$(date +%Y%m%d-%H%M%S).log"

    log_info "=========================================="
    log_info "Building: $spec (attempt $attempt)"
    log_info "Log file: $log_file"
    log_info "=========================================="

    update_state "$spec" "BUILDING" "$log_file"

    if ! fetch_sources "$spec"; then
        update_state "$spec" "FAILED" "$log_file"
        return 1
    fi

    local build_cmd=("$PROJECT_ROOT/mql" build "$spec")
    if [[ "$SKIP_TESTS" == true ]]; then
        build_cmd+=("--skip-tests")
    fi

    if [[ "$DRY_RUN" == true ]]; then
        log_info "[DRY-RUN] Would resolve BuildRequires from local repositories for $spec"
        log_info "[DRY-RUN] Would execute: ${build_cmd[*]}"
        update_state "$spec" "SUCCESS" "$log_file"
        return 0
    fi

    local start_time
    start_time="$(date +%s)"
    local build_status=0

    # Pre-build: fix RPM DB ownership and clear lock on host base layer
    # Also ensure upper layer /etc, /var, and /var/tmp have root ownership for snapshot verification and build directories
    local pre_rootfs="${MQL_ROOTFS:-}"
    if [[ -f "$PROJECT_ROOT/mql.conf" ]]; then
        # shellcheck source=/dev/null
        source "$PROJECT_ROOT/mql.conf" 2>/dev/null || true
    fi
    if [[ -f "$PROJECT_ROOT/mql.local" ]]; then
        # shellcheck source=/dev/null
        source "$PROJECT_ROOT/mql.local" 2>/dev/null || true
    fi
    local rootfs_path="${pre_rootfs:-$(get_rootfs_path)}"
    local rpmdb_base="$rootfs_path/base/var/lib/rpm"
    if ! sudo -n chown -R root:root "$rpmdb_base/" 2>/dev/null; then
        log_error "Failed to fix RPM DB ownership on host for $spec" >&2
        update_state "$spec" "FAILED" "$log_file"
        return "$CHAIN_PREREQUISITE_FAILURE"
    fi
    sudo -n rm -f "$rpmdb_base/.rpm.lock"
    # Ensure upper layer /etc, /var, and /var/tmp have root ownership for snapshot verification and build directories
    sudo -n chown -R root:root "$rootfs_path/layers/upper/etc" "$rootfs_path/layers/upper/var" 2>/dev/null || true
    sudo -n mkdir -p "$rootfs_path/layers/upper/var/tmp"
    sudo -n chown -R root:root "$rootfs_path/layers/upper/var/tmp" 2>/dev/null || true

    if ! install_build_requires "$spec" > "$log_file" 2>&1; then
        log_error "Unresolvable BuildRequires for $spec (see: $log_file)"
        cat "$log_file" >&2
        update_state "$spec" "FAILED" "$log_file"
        return "$CHAIN_PREREQUISITE_FAILURE"
    fi

    if [[ "$VERBOSE" == true ]]; then
        "${build_cmd[@]}" 2>&1 | tee -a "$log_file" || build_status=$?
    else
        "${build_cmd[@]}" >> "$log_file" 2>&1 || build_status=$?
    fi

    local duration=$(( $(date +%s) - start_time ))

    if (( build_status == 0 )); then
        log_info "$spec built successfully in ${duration}s"
        if ! "$PROJECT_ROOT/mql" repo update all >> "$log_file" 2>&1; then
            log_error "Failed to update repository metadata after building $spec (see: $log_file)"
            update_state "$spec" "FAILED" "$log_file" "$duration"
            return "$CHAIN_PREREQUISITE_FAILURE"
        fi
        update_state "$spec" "SUCCESS" "$log_file" "$duration"

        if [[ "$VERBOSE" != true ]]; then
            echo "  Last 5 lines of log:" >&2
            tail -5 "$log_file" | sed 's/^/    /' >&2
        fi
        return 0
    else
        log_error "$spec failed after ${duration}s"
        log_error "See full log: $log_file"
        tail -20 "$log_file" | sed 's/^/  /' >&2
        if (( build_status == BUILD_BACKUP_FAILURE )); then
            update_state "$spec" "FAILED" "$log_file" "$duration"
            return "$build_status"
        fi

        # Heal mode: try auto-fix and retry
        if [[ "$HEAL_MODE" == true && $attempt -lt $MAX_HEAL_RETRIES ]]; then
            log_info "Attempting to auto-heal $spec..."
            if heal_spec "$spec" "$log_file"; then
                log_info "Healed! Retrying (attempt $((attempt + 1)))..."
                build_spec "$spec" $((attempt + 1))
                return $?
            else
                log_error "Could not auto-heal $spec"
            fi
        fi

        update_state "$spec" "FAILED" "$log_file" "$duration"
        return 1
    fi
}

# Count RPMs built for a spec
count_rpms() {
    local spec="$1"
    local count=0
    for arch_dir in x86_64 i686; do
        local dir="$PROJECT_ROOT/RPMS/$arch_dir"
        [[ -d "$dir" ]] || continue
        for f in "$dir/${spec}"-[0-9]*.rpm "$dir/${spec}"-[a-z]*-[0-9]*.rpm; do
            [[ -f "$f" ]] && ((count++)) || true
        done
    done
    echo "$count"
}

# Detect which archs have RPMs for a spec
detect_archs() {
    local spec="$1"
    local archs=""
    for arch_dir in x86_64 i686; do
        local dir="$PROJECT_ROOT/RPMS/$arch_dir"
        [[ -d "$dir" ]] || continue
        if ls "$dir/${spec}"-[0-9]*.rpm "$dir/${spec}"-[a-z]*-[0-9]*.rpm &>/dev/null 2>&1; then
            if [[ -n "$archs" ]]; then
                archs="${archs},${arch_dir}"
            else
                archs="${arch_dir}"
            fi
        fi
    done
    echo "${archs:-none}"
}

# Generate JSON output from state file
generate_json_output() {
    local output_file="${1:-}"

    if [[ ! -f "$STATE_FILE" ]]; then
        log_error "No state file found at $STATE_FILE"
        return 1
    fi

    local json="{"
    json+='"specs":['

    local first=true
    while IFS='|' read -r name status timestamp log_file duration; do
        [[ "$first" == true ]] || json+=','
        first=false

        local rpm_count=0
        local archs=""
        if [[ "$status" == "SUCCESS" ]]; then
            rpm_count=$(count_rpms "$name")
            archs=$(detect_archs "$name")
        fi

        local log_entry="${log_file:-}"
        local log_escaped="${log_entry//\\/\\\\}"
        log_escaped="${log_escaped//\"/\\\"}"

        json+='{"name":"'"$name"'","status":"'"$status"'","duration_s":'"${duration:-0}"',"log":"'"$log_escaped"'","arch":"'"$archs"'","rpm_count":'"$rpm_count"'}'
    done < "$STATE_FILE"

    json+='],'

    local success=0 failed=0 skipped=0 total=0
    while IFS='|' read -r name status timestamp log_file duration; do
        case "$status" in
            SUCCESS) ((success++));;
            FAILED) ((failed++));;
            SKIPPED) ((skipped++));;
        esac
        ((total++))
    done < "$STATE_FILE"

    json+='"summary":{"success":'"$success"',"failed":'"$failed"',"skipped":'"$skipped"',"total":'"$total"'}'
    json+='}'

    if [[ -n "$output_file" ]]; then
        echo "$json" > "$output_file"
        log_info "JSON output written to: $output_file"
    else
        echo "$json"
    fi
}

# Launch async build in detached tmux session
build_async() {
    local spec="$1"
    local timestamp
    timestamp="$(date +%Y%m%d-%H%M%S)"
    local session_name="build-${spec}-${timestamp}"
    mkdir -p "$LOG_DIR"
    local log_file="$LOG_DIR/${spec}-async-${timestamp}.log"

    log_info "Starting async build: $spec"
    log_info "tmux session: $session_name"
    log_info "Log file: $log_file"

    # Build the inline build command
    local build_flags=()
    [[ "$SKIP_TESTS" == true ]] && build_flags+=("--skip-tests")
    [[ "$HEAL_MODE" == true ]] && build_flags+=("--heal")
    [[ "$VERBOSE" == true ]] && build_flags+=("--verbose")

    local inner_cmd="$SCRIPT_DIR/build-chain.sh $spec ${build_flags[*]:-} 2>&1 | tee '$log_file'; echo BUILD_EXIT:\$?"

    tmux kill-session -t "$session_name" 2>/dev/null || true
    tmux new-session -d -s "$session_name" -n "build-$spec" "bash -c '$inner_cmd'"

    echo ""
    echo "=========================================="
    echo "Async build started in tmux session: $session_name"
    echo ""
    echo "To monitor:"
    echo "  tmux attach-session -t $session_name"
    echo ""
    echo "To check log:"
    echo "  tail -f $log_file"
    echo ""
    echo "To check status:"
    echo "  ./scripts/check-build-status.sh $spec"
    echo "=========================================="
}

# Print final summary
print_summary() {
    local success=0
    local failed=0
    local skipped=0
    local pending=0

    log_info ""
    log_info "=========================================="
    log_info "BUILD SUMMARY"
    log_info "=========================================="

    while IFS='|' read -r name status timestamp log_file duration; do
        case "$status" in
            SUCCESS)
                success=$((success + 1))
                echo "  [OK] $name" >&2
                ;;
            FAILED)
                failed=$((failed + 1))
                echo "  [FAIL] $name (see: $log_file)" >&2
                ;;
            SKIPPED)
                skipped=$((skipped + 1))
                echo "  [SKIP] $name" >&2
                ;;
            *)
                pending=$((pending + 1))
                echo "  [?] $name ($status)" >&2
                ;;
        esac
    done < "$STATE_FILE"

    log_info "------------------------------------------"
    log_info "Success: $success | Failed: $failed | Skipped: $skipped | Pending: $pending"
    log_info "State file: $STATE_FILE"
    log_info "=========================================="

    if [[ $failed -gt 0 ]]; then
        log_error "Some builds failed! To resume:"
        log_error "  ./build-chain.sh SPECS --resume"
        log_error "To skip failed and continue:"
        log_error "  ./build-chain.sh SPECS --skip-failed"
        return 1
    fi

    if [[ $pending -gt 0 ]]; then
        log_warn "Some specs still pending. To resume:"
        log_warn "  ./build-chain.sh SPECS --resume"
        return 1
    fi

    log_info "All builds completed successfully!"
    return 0
}

# Main execution
main() {
    parse_args "$@"

    # --json implies --continue-on-failure (don't stop at first failure)
    if [[ "$JSON_MODE" == true ]]; then
        CONTINUE_ON_FAILURE=true
    fi

    # Collect spec list
    if [[ "$BUILD_ALL" == true ]]; then
        SPECS_LIST="$(collect_all_specs)"
    fi

    if [[ -z "$SPECS_LIST" ]]; then
        log_error "No specs specified!"
        show_help
        exit 1
    fi

    parse_specs "$SPECS_LIST"

    log_info "Build chain: ${SPECS_ARRAY[*]}"
    log_info "Total specs: ${#SPECS_ARRAY[@]}"

    verify_specs
    mkdir -p "$LOG_DIR"

    # Async mode: delegate to tmux sessions
    if [[ "$ASYNC_MODE" == true ]]; then
        for spec in "${SPECS_ARRAY[@]}"; do
            build_async "$spec"
        done
        exit 0
    fi

    init_state

    local exit_code=0 build_status
    for spec in "${SPECS_ARRAY[@]}"; do
        if should_skip "$spec"; then
            continue
        fi

        build_status=0
        build_spec "$spec" || build_status=$?
        if (( build_status == BUILD_BACKUP_FAILURE )); then
            return "$build_status"
        fi
        if (( build_status != 0 )); then
            exit_code=1
            if (( build_status == CHAIN_PREREQUISITE_FAILURE )) || [[ "$CONTINUE_ON_FAILURE" != true ]]; then
                log_error ""
                log_error "Build chain stopped at: $spec"
                log_error "Fix the issue and resume with: --resume"
                if (( build_status != CHAIN_PREREQUISITE_FAILURE )); then
                    log_error "Or use --continue-on-failure to skip failed specs and continue."
                fi
                break
            else
                log_warn "Continuing with next spec after failure (--continue-on-failure)..."
            fi
        fi
    done

    print_summary || exit_code=1

    # Generate JSON output if requested
    if [[ "$JSON_MODE" == true ]]; then
        if [[ -n "$JSON_FILE" ]]; then
            generate_json_output "$JSON_FILE"
        else
            generate_json_output
        fi
    fi

    exit $exit_code
}

main "$@"
