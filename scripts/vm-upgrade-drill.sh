#!/usr/bin/env bash
# scripts/vm-upgrade-drill.sh - R2 upgrade drill for Maqui Linux.
#
# Orchestrates the already-existing pieces to test dnf5 upgrade across
# repository snapshots. This is a thin wrapper; the real work is done by
# mql build, createrepo_c, vm-install.sh and evidence-manifest.sh.
#
# Usage:
#   vm-upgrade-drill.sh run [--dry-run] [--unsigned]
#       [--repo-root DIR] [--evidence DIR] [--iso ISO] [--firmware bios|uefi]
#       [--answers DIR] [--arch A] [--timeout S] [--memory M] [--cpus C]
#       [--odd-task T]
#
# Exit codes: 0 success, 1 guest failure, 2 usage or malformed input,
# 3 unsigned fixture RPMs (sign them, then run again).

set -euo pipefail

if [[ -z "${MQL_PROJECT_ROOT:-}" ]]; then
    MQL_PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fi

# shellcheck disable=SC1091
source "$MQL_PROJECT_ROOT/lib/arch.sh"
# shellcheck disable=SC1091
source "$MQL_PROJECT_ROOT/lib/common.sh"

DRY_RUN=0
UNSIGNED=0
REPO_ROOT="${MQL_PROJECT_ROOT}/RPMS"
EVIDENCE_DIR="${MQL_PROJECT_ROOT}/evidence/upgrade-drill"
ISO=""
FIRMWARE="bios"
ANSWERS_DIR="${MQL_PROJECT_ROOT}/tests/fixtures/answers/bios-ext4-plain"
ARCH=""
TIMEOUT=600
MEMORY="2G"
CPUS=2
ODD_TASK="master-plan/R2.7"
HTTP_PORT=8080
HTTP_BIND="127.0.0.1"
PROBE_NAME="maqui-upgrade-probe"
PROBE_COUNT=5
HTTP_PID=0

usage() {
    cat >&2 <<'EOF'
Usage: vm-upgrade-drill.sh run [--dry-run] [--unsigned]
       [--repo-root DIR] [--evidence DIR] [--iso ISO] [--firmware bios|uefi]
       [--answers DIR] [--arch A] [--timeout S] [--memory M] [--cpus C]
       [--odd-task T]

Test dnf5 upgrade from repository snapshot A (v1) to snapshot B (v2),
then from snapshot B to the real candidate repository.

--unsigned is the development lane: the fixtures are not signature-checked and
the guest repositories use gpgcheck=0. Evidence from it cannot close R2.7.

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

_stop_http() {
    if ((HTTP_PID != 0)); then
        kill "$HTTP_PID" 2> /dev/null || true
        wait "$HTTP_PID" 2> /dev/null || true
        HTTP_PID=0
    fi
}

trap '_stop_http' EXIT

_ensure_fixture_inputs() {
    local version src="$MQL_PROJECT_ROOT/SOURCES/$PROBE_NAME" tmp spec_file=""
    if declare -F mql_spec_file >/dev/null 2>&1; then
        spec_file="$(mql_spec_file "$PROBE_NAME" "$MQL_PROJECT_ROOT")" || spec_file=""
    fi
    if [[ -z "$spec_file" ]]; then
        spec_file="$MQL_PROJECT_ROOT/packages/$PROBE_NAME/$PROBE_NAME.spec"
        _run_cmd mkdir -p "$MQL_PROJECT_ROOT/packages/$PROBE_NAME" "$MQL_PROJECT_ROOT/SPECS"
        _run_cmd cp "$MQL_PROJECT_ROOT/tests/fixtures/specs/$PROBE_NAME.spec" "$spec_file"
        _run_cmd ln -sfn "../packages/$PROBE_NAME/$PROBE_NAME.spec" "$MQL_PROJECT_ROOT/SPECS/$PROBE_NAME.spec"
    fi
    for version in 1 2; do
        [[ ! -f "$src-$version.tar.gz" ]] || continue
        if ((DRY_RUN)); then
            echo "+ tar -czf $src-$version.tar.gz $PROBE_NAME-$version"
            continue
        fi
        tmp="$(mktemp -d)"
        mkdir "$tmp/$PROBE_NAME-$version"
        printf '#!/bin/sh\necho %s\n' "$version" > "$tmp/$PROBE_NAME-$version/probe.sh"
        tar -czf "$src-$version.tar.gz" -C "$tmp" "$PROBE_NAME-$version"
        rm -rf "$tmp"
    done
}

# _build_snapshot <name> <version> - build the fixture once into <name>.
_build_snapshot() {
    local name="$1" version="$2"
    local dir="$REPO_ROOT/upgrade-snapshots/$name/noarch/testing"
    local -a rpms=()
    shopt -s nullglob
    rpms=("$dir/$PROBE_NAME-$version-"*.rpm)
    shopt -u nullglob
    if [[ ${#rpms[@]} -gt 0 ]]; then
        echo "Reusing $PROBE_NAME $version already present in snapshot $name"
        return 0
    fi
    _run_cmd "$MQL_PROJECT_ROOT/mql" build "$PROBE_NAME" --define "probe_version $version"
    _run_cmd mkdir -p "$dir"
    if ((DRY_RUN)); then
        echo "+ cp $MQL_PROJECT_ROOT/RPMS/noarch/$PROBE_NAME-$version-*.noarch.rpm $dir/"
    else
        shopt -s nullglob
        rpms=("$MQL_PROJECT_ROOT/RPMS/noarch/$PROBE_NAME-$version-"*.noarch.rpm)
        shopt -u nullglob
        [[ ${#rpms[@]} -gt 0 ]] || _die "mql build left no $PROBE_NAME $version in RPMS/noarch"
        cp "${rpms[@]}" "$dir/"
    fi
}

_check_fixture_signatures() {
    local name="$1" dir="$REPO_ROOT/upgrade-snapshots/$1/noarch/testing"
    local -a expect=()
    [[ -z "${MQL_SIGN_FINGERPRINT:-}" ]] || expect=(--expect "$MQL_SIGN_FINGERPRINT")
    if ! "$MQL_PROJECT_ROOT/scripts/verify-repo-signatures.sh" "${expect[@]}" "$dir" > /dev/null 2>&1; then
        echo "vm-upgrade-drill: fixture RPMs in $dir are not signed" >&2
        echo "Run: MQL_SIGN_REPO=$REPO_ROOT/upgrade-snapshots/$name scripts/batch-sign-rpms.sh --channel testing noarch" >&2
        echo "Then re-run vm-upgrade-drill.sh (signed fixtures are reused, not rebuilt)" >&2
        exit 3
    fi
}

# _write_answers <dir> - the answers copy for vm-install: the originals plus
# the upgrade probe and its marker count.
_write_answers() {
    local dest="$1" gpgcheck=1 candidate_repos probe
    ((!UNSIGNED)) || gpgcheck=0
    local arch_dir
    arch_dir="$(arch_repo_dir "$ARCH")"
    probe="$(cat <<'PROBE_EOF'
#!/bin/sh
# Upgrade drill probe: installs v1 from snapshot A, upgrades to v2 from B,
# then upgrades the whole system from the candidate repository.

host=http://10.0.2.2:@@PORT@@

mark() {
    printf 'MAQUI_PROBE_%s_EXIT:%s\n' "$1" "$2"
}

run() {
    n=$1
    shift
    "$@" >/dev/null 2>&1
    mark "$n" "$?"
}

repo() {
    printf '[%s]\nname=%s\nbaseurl=%s\nenabled=1\ngpgcheck=@@GPGCHECK@@\nrepo_gpgcheck=0\ngpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-maquilinux\n' \
        "$1" "$1" "$2" > "/etc/yum.repos.d/$1.repo"
}

version() {
    cat /usr/share/maqui-upgrade-probe/version
}

install_v1() {
    repo maqui-snapshot-a "$host/upgrade-snapshots/A/noarch/testing" &&
        dnf5 install -y --refresh --repo=maqui-snapshot-a maqui-upgrade-probe &&
        [ "$(version)" = 1 ]
}

upgrade_v2() {
    repo maqui-snapshot-b "$host/upgrade-snapshots/B/noarch/testing" &&
        dnf5 upgrade -y --refresh --repo=maqui-snapshot-b maqui-upgrade-probe
}

is_v2() {
    [ "$(version)" = 2 ]
}

upgrade_candidate() {
    repo maqui-candidate-arch "$host/@@ARCHDIR@@" &&
        repo maqui-candidate-noarch "$host/noarch" &&
        dnf5 upgrade -y --refresh --repo=maqui-candidate-arch --repo=maqui-candidate-noarch
}

run 1 install_v1
run 2 upgrade_v2
run 3 is_v2
run 4 upgrade_candidate
run 5 is_v2

poweroff
PROBE_EOF
)"
    probe="${probe//@@PORT@@/$HTTP_PORT}"
    probe="${probe//@@GPGCHECK@@/$gpgcheck}"
    probe="${probe//@@ARCHDIR@@/$arch_dir}"
    rm -rf "$dest"
    mkdir -p "$dest"
    cp -R "$ANSWERS_DIR/." "$dest/"
    printf '%s\n' "$probe" > "$dest/probe.sh"
    chmod 755 "$dest/probe.sh"
    printf '%s\n' "$PROBE_COUNT" > "$dest/expect"
}

cmd_run() {
    local cmd=""
    while [ $# -gt 0 ]; do
        case "$1" in
            run) cmd="run"; shift ;;
            --dry-run) DRY_RUN=1; shift ;;
            --unsigned) UNSIGNED=1; shift ;;
            --repo-root) REPO_ROOT="${2:-}"; shift 2 ;;
            --evidence) EVIDENCE_DIR="${2:-}"; shift 2 ;;
            --iso) ISO="${2:-}"; shift 2 ;;
            --firmware) FIRMWARE="${2:-}"; shift 2 ;;
            --answers) ANSWERS_DIR="${2:-}"; shift 2 ;;
            --arch) ARCH="${2:-}"; shift 2 ;;
            --timeout) TIMEOUT="${2:-}"; shift 2 ;;
            --memory) MEMORY="${2:-}"; shift 2 ;;
            --cpus) CPUS="${2:-}"; shift 2 ;;
            --odd-task) ODD_TASK="${2:-}"; shift 2 ;;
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
    if ((!DRY_RUN)); then
        command -v createrepo_c > /dev/null || _die "createrepo_c not found"
        command -v python3 > /dev/null || _die "python3 not found"
    fi

    local snap_root="$REPO_ROOT/upgrade-snapshots"

    echo "=== Preparing the $PROBE_NAME fixture inputs ==="
    _ensure_fixture_inputs

    echo "=== Building $PROBE_NAME v1 into snapshot A and v2 into snapshot B ==="
    _build_snapshot A 1
    _build_snapshot B 2

    echo "=== Checking fixture RPM signatures ==="
    if ((UNSIGNED)); then
        echo "--unsigned: fixture signatures are not checked, guest gpgcheck=0"
    elif ((DRY_RUN)); then
        echo "+ scripts/verify-repo-signatures.sh $snap_root/A/noarch/testing"
        echo "+ scripts/verify-repo-signatures.sh $snap_root/B/noarch/testing"
    else
        _check_fixture_signatures A
        _check_fixture_signatures B
    fi

    echo "=== Indexing the snapshots ==="
    if ((DRY_RUN)); then
        echo "+ createrepo_c --update $snap_root/A/noarch/testing"
        echo "+ createrepo_c --update $snap_root/B/noarch/testing"
        echo "+ sha256sum $snap_root/A/noarch/testing/*.rpm $snap_root/B/noarch/testing/*.rpm > $EVIDENCE_DIR/fixture-sha256.txt"
    else
        mkdir -p "$EVIDENCE_DIR"
        createrepo_c --update "$snap_root/A/noarch/testing"
        createrepo_c --update "$snap_root/B/noarch/testing"
        sha256sum "$snap_root/A/noarch/testing/"*.rpm "$snap_root/B/noarch/testing/"*.rpm > "$EVIDENCE_DIR/fixture-sha256.txt"
    fi

    echo "=== Starting HTTP server for the repositories on $HTTP_BIND:$HTTP_PORT ==="
    if ((DRY_RUN)); then
        echo "+ python3 -m http.server $HTTP_PORT --bind $HTTP_BIND --directory $REPO_ROOT"
    else
        python3 -m http.server "$HTTP_PORT" --bind "$HTTP_BIND" --directory "$REPO_ROOT" > /dev/null 2>&1 &
        HTTP_PID=$!
        sleep 1
        kill -0 "$HTTP_PID" 2> /dev/null || _die "the HTTP server did not start on $HTTP_BIND:$HTTP_PORT"
    fi

    echo "=== Running vm-install.sh with the upgrade probe ==="
    local answers="$EVIDENCE_DIR/answers-src"
    local manifest="$EVIDENCE_DIR/manifest.json"
    local install_args=(
        run
        --iso "$ISO"
        --firmware "$FIRMWARE"
        --answers "$answers"
        --evidence "$EVIDENCE_DIR/install"
        --manifest "$manifest"
        --arch "$ARCH"
        --timeout "$TIMEOUT"
        --memory "$MEMORY"
        --cpus "$CPUS"
        --net user
        --boots 1
        --odd-task "$ODD_TASK"
    )
    if ((DRY_RUN)); then
        echo "+ write the upgrade probe and expect=$PROBE_COUNT into $answers"
        echo "+ scripts/vm-install.sh ${install_args[*]}"
    else
        _write_answers "$answers"
        "$MQL_PROJECT_ROOT/scripts/vm-install.sh" "${install_args[@]}"
    fi

    echo "=== Upgrade drill complete; manifest: $manifest ==="
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    cmd_run "$@"
fi
