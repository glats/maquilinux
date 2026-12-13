#!/usr/bin/env bash
# scripts/vm-upgrade-drill.sh - R2 upgrade drill for Maqui Linux.
#
# Orchestrates the already-existing pieces to test dnf5 upgrade across
# repository snapshots. This is a thin wrapper; the real work is done by
# mql build, vm-install.sh, vm-probe.sh, lib/repo.sh and evidence-manifest.sh.
#
# Usage:
#   vm-upgrade-drill.sh run [--dry-run]
#       [--repo-root DIR] [--evidence DIR] [--iso ISO] [--firmware bios|uefi]
#       [--answers DIR] [--arch A] [--timeout S] [--memory M] [--cpus C]
#
# Exit codes: 0 success, 1 guest failure, 2 usage or malformed input,
# 3 unsigned fixture RPMs (user must sign them).

set -euo pipefail

if [[ -z "${MQL_PROJECT_ROOT:-}" ]]; then
    MQL_PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fi

# shellcheck disable=SC1091
source "$MQL_PROJECT_ROOT/lib/repo.sh"
# shellcheck disable=SC1091
source "$MQL_PROJECT_ROOT/lib/common.sh"

DRY_RUN=0
REPO_ROOT="${MQL_PROJECT_ROOT}/RPMS"
EVIDENCE_DIR="${MQL_PROJECT_ROOT}/evidence/upgrade-drill"
ISO=""
FIRMWARE="bios"
ANSWERS_DIR="${MQL_PROJECT_ROOT}/tests/fixtures/answers/bios-ext4-plain"
ARCH=""
TIMEOUT=600
MEMORY="2G"
CPUS=2
HTTP_PORT=8080
HTTP_BIND="127.0.0.1"

usage() {
    cat >&2 <<'EOF'
Usage: vm-upgrade-drill.sh run [--dry-run]
       [--repo-root DIR] [--evidence DIR] [--iso ISO] [--firmware bios|uefi]
       [--answers DIR] [--arch A] [--timeout S] [--memory M] [--cpus C]

Test dnf5 upgrade from repository snapshot A (v1) to snapshot B (v2),
then from snapshot B to the real candidate repository.

Exit codes: 0 success, 1 guest failure, 2 usage error, 3 unsigned fixtures.
EOF
}

_die() {
    echo "vm-upgrade-drill: $1" >&2
    exit 2
}

_run_cmd() {
    if ((DRY_RUN)); then
        echo "+ $*"
    else
        "$@"
    fi
}

_check_fixture_signatures() {
    local dir="$1"
    if ! "$MQL_PROJECT_ROOT/scripts/verify-repo-signatures.sh" "$dir" >/dev/null 2>&1; then
        echo "vm-upgrade-drill: fixture RPMs in $dir are not signed" >&2
        echo "Run: scripts/batch-sign-rpms.sh $dir" >&2
        echo "Then re-run vm-upgrade-drill.sh" >&2
        exit 3
    fi
}

_build_probe_rpm() {
    local version="$1" arch="$2" outdir="$3"
    local spec="$MQL_PROJECT_ROOT/tests/fixtures/specs/maqui-upgrade-probe.spec"

    _run_cmd mql build "$spec" --define "probe_version $version" --arch "$arch"
    _run_cmd mql repo update "$arch"

    # Copy built RPMs to the snapshot directory
    local rpms_dir="$MQL_PROJECT_ROOT/RPMS"
    local repo_name
    repo_name="$(arch_repo_dir "$arch")"
    mkdir -p "$outdir/$repo_name"
    _run_cmd cp "$rpms_dir/$repo_name/maqui-upgrade-probe-$version"-*.rpm "$outdir/$repo_name/"
}

cmd_run() {
    local cmd=""
    while [ $# -gt 0 ]; do
        case "$1" in
            run) cmd="run"; shift ;;
            --dry-run) DRY_RUN=1; shift ;;
            --repo-root) REPO_ROOT="${2:-}"; shift 2 ;;
            --evidence) EVIDENCE_DIR="${2:-}"; shift 2 ;;
            --iso) ISO="${2:-}"; shift 2 ;;
            --firmware) FIRMWARE="${2:-}"; shift 2 ;;
            --answers) ANSWERS_DIR="${2:-}"; shift 2 ;;
            --arch) ARCH="${2:-}"; shift 2 ;;
            --timeout) TIMEOUT="${2:-}"; shift 2 ;;
            --memory) MEMORY="${2:-}"; shift 2 ;;
            --cpus) CPUS="${2:-}"; shift 2 ;;
            *) _die "unknown argument: $1" ;;
        esac
    done

    [[ "$cmd" == "run" ]] || _die "missing subcommand (run)"
    [[ -n "$ISO" ]] || _die "missing required --iso"
    [[ -r "$ISO" ]] || _die "no such iso: $ISO"
    [[ -f "$ANSWERS_DIR/install.conf" ]] || _die "answers dir needs install.conf: $ANSWERS_DIR"
    [[ "$FIRMWARE" == "bios" || "$FIRMWARE" == "uefi" ]] || _die "--firmware must be bios or uefi"
    [[ -n "$ARCH" ]] || ARCH="$(arch_list | head -n1)"
    arch_is_known "$ARCH" || _die "unknown architecture: $ARCH"

    # Snapshot directories
    local snap_a="$REPO_ROOT/upgrade-snapshots/A"
    local snap_b="$REPO_ROOT/upgrade-snapshots/B"

    # Step 1: Build probe v1 into snapshot A
    echo "=== Building maqui-upgrade-probe v1 into snapshot A ==="
    _build_probe_rpm 1 "$ARCH" "$snap_a"

    # Step 2: Build probe v2 into snapshot B
    echo "=== Building maqui-upgrade-probe v2 into snapshot B ==="
    _build_probe_rpm 2 "$ARCH" "$snap_b"

    # Step 3: Check signatures
    echo "=== Checking fixture RPM signatures ==="
    if ((!DRY_RUN)); then
        _check_fixture_signatures "$snap_a"
        _check_fixture_signatures "$snap_b"
    else
        echo "+ scripts/verify-repo-signatures.sh $snap_a"
        echo "+ scripts/verify-repo-signatures.sh $snap_b"
    fi

    # Step 4: Start HTTP server for snapshots
    echo "=== Starting HTTP server for snapshots on $HTTP_BIND:$HTTP_PORT ==="
    local http_pid=0
    if ((!DRY_RUN)); then
        python3 -m http.server "$HTTP_PORT" --bind "$HTTP_BIND" --directory "$REPO_ROOT/upgrade-snapshots" &
        http_pid=$!
        sleep 1
    else
        echo "+ python3 -m http.server $HTTP_PORT --bind $HTTP_BIND --directory $REPO_ROOT/upgrade-snapshots"
    fi

    # Step 5: Generate probe that installs v1 from A, upgrades to v2 from B,
    # then upgrades whole system from candidate repo
    local probe_dir="$EVIDENCE_DIR/probe"
    mkdir -p "$probe_dir"
    local probe_script="$probe_dir/upgrade-probe.sh"

    cat > "$probe_script" <<'PROBE_EOF'
#!/bin/sh
# Upgrade drill probe: installs v1 from snapshot A, upgrades to v2 from B,
# then upgrades whole system from candidate repo.

mark() {
    printf 'MAQUI_PROBE_%s_EXIT:%s\n' "$1" "$2"
}

run() {
    n=$1
    shift
    "$@" >/dev/null 2>&1
    mark "$n" "$?"
}

# Probe 1: Verify v1 is installed
run 1 sh -c 'cat /usr/share/maqui-upgrade-probe/version | grep -qx 1'

# Probe 2: Configure dnf repo to snapshot B and upgrade
run 2 sh -c '
    cat > /etc/yum.repos.d/maqui-snapshot-b.repo <<EOF
[maqui-snapshot-b]
name=Maqui Snapshot B
baseurl=http://10.0.2.2:8080/B/x86_64
enabled=1
gpgcheck=1
repo_gpgcheck=0
EOF
    dnf5 upgrade -y maqui-upgrade-probe
'

# Probe 3: Verify v2 is installed after upgrade
run 3 sh -c 'cat /usr/share/maqui-upgrade-probe/version | grep -qx 2'

# Probe 4: Configure dnf repo to candidate repo and full system upgrade
run 4 sh -c '
    cat > /etc/yum.repos.d/maqui-candidate.repo <<EOF
[maqui-candidate]
name=Maqui Candidate
baseurl=http://10.0.2.2:8080/x86_64
enabled=1
gpgcheck=1
repo_gpgcheck=0
EOF
    dnf5 upgrade -y --refresh
'

# Probe 5: Verify v2 still installed after full upgrade
run 5 sh -c 'cat /usr/share/maqui-upgrade-probe/version | grep -qx 2'

poweroff
PROBE_EOF

    chmod 755 "$probe_script"

    # Step 6: Run vm-install.sh with the probe
    echo "=== Running vm-install.sh with upgrade probe ==="
    local install_evidence="$EVIDENCE_DIR/install"
    local install_args=(
        run
        --iso "$ISO"
        --firmware "$FIRMWARE"
        --answers "$ANSWERS_DIR"
        --evidence "$install_evidence"
        --arch "$ARCH"
        --timeout "$TIMEOUT"
        --memory "$MEMORY"
        --cpus "$CPUS"
    )

    if ((DRY_RUN)); then
        echo "+ scripts/vm-install.sh ${install_args[*]}"
        echo "+   (with custom probe at $probe_script)"
    else
        # Replace the probe in the answers directory
        cp "$probe_script" "$install_evidence/answers/probe.sh"
        _run_cmd "$MQL_PROJECT_ROOT/scripts/vm-install.sh" "${install_args[@]}"
    fi

    # Step 7: Boot the installed disk again (R2.5 probes)
    echo "=== Booting installed disk (R2.5 probes) ==="
    local boot_evidence="$EVIDENCE_DIR/boot"
    local boot_args=(
        run
        --iso "$ISO"
        --firmware "$FIRMWARE"
        --answers "$ANSWERS_DIR"
        --evidence "$boot_evidence"
        --arch "$ARCH"
        --timeout "$TIMEOUT"
        --memory "$MEMORY"
        --cpus "$CPUS"
        --skip-install
    )

    if ((DRY_RUN)); then
        echo "+ scripts/vm-install.sh ${boot_args[*]}"
    else
        _run_cmd "$MQL_PROJECT_ROOT/scripts/vm-install.sh" "${boot_args[@]}"
    fi

    # Step 8: Emit evidence manifest
    echo "=== Emitting evidence manifest ==="
    local manifest="$EVIDENCE_DIR/manifest.json"
    local em="$MQL_PROJECT_ROOT/scripts/evidence-manifest.sh"

    if ((DRY_RUN)); then
        echo "+ $em init $manifest --kind test --stage R2 --role qualifier --arch $ARCH --odd-task master-plan/R2.7"
        echo "+ $em add-input $manifest $ISO"
        echo "+ $em add-artifact $manifest $install_evidence/install/serial.log"
        echo "+ $em add-artifact $manifest $boot_evidence/boot-1/serial.log"
        echo "+ $em finalize $manifest"
    else
        _run_cmd "$em" init "$manifest" --kind test --stage R2 --role qualifier --arch "$ARCH" --odd-task master-plan/R2.7
        _run_cmd "$em" add-input "$manifest" "$ISO"
        _run_cmd "$em" add-artifact "$manifest" "$install_evidence/install/serial.log"
        _run_cmd "$em" add-artifact "$manifest" "$boot_evidence/boot-1/serial.log"
        _run_cmd "$em" finalize "$manifest"
    fi

    # Cleanup HTTP server
    if ((!DRY_RUN)) && [[ $http_pid -ne 0 ]]; then
        kill "$http_pid" 2>/dev/null || true
        wait "$http_pid" 2>/dev/null || true
    fi

    echo "=== Upgrade drill complete ==="
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    cmd_run "$@"
fi