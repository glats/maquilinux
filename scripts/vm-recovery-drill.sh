#!/usr/bin/env bash
# scripts/vm-recovery-drill.sh - R2 recovery drill for Maqui Linux.
#
# Tests disaster recovery: boots live ISO in probe mode with installed disk
# attached, runs rescue operations (deletes grub.cfg, reinstalls bootloader),
# then boots the repaired disk and verifies R2.5 probes pass.
#
# Usage:
#   vm-recovery-drill.sh run [--dry-run]
#       [--iso ISO] [--firmware bios|uefi] [--answers DIR] [--evidence DIR]
#       [--disk IMAGE] [--arch A] [--timeout S] [--memory M] [--cpus C]
#       [--odd-task T]
#
# Exit codes: 0 success, 1 guest failure, 2 usage or malformed input.

set -euo pipefail

if [[ -z "${MQL_PROJECT_ROOT:-}" ]]; then
    MQL_PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fi

# shellcheck disable=SC1091
source "$MQL_PROJECT_ROOT/lib/arch.sh"
# shellcheck disable=SC1091
source "$MQL_PROJECT_ROOT/lib/common.sh"

DRY_RUN=0
ISO=""
FIRMWARE="bios"
ANSWERS_DIR="${MQL_PROJECT_ROOT}/tests/fixtures/answers/bios-ext4-plain"
EVIDENCE_DIR="${MQL_PROJECT_ROOT}/evidence/recovery-drill"
DISK_IMAGE=""
ARCH=""
TIMEOUT=600
MEMORY="2G"
CPUS=2
ODD_TASK="master-plan/R2.8"

usage() {
    cat >&2 <<'EOF'
Usage: vm-recovery-drill.sh run [--dry-run]
       [--iso ISO] [--firmware bios|uefi] [--answers DIR] [--evidence DIR]
       [--disk IMAGE] [--arch A] [--timeout S] [--memory M] [--cpus C]
       [--odd-task T]

Test disaster recovery: boot live ISO with installed disk, run rescue
operations, then boot repaired disk and verify R2.5 probes.

Exit codes: 0 success, 1 guest failure, 2 usage error.
EOF
}

_die() {
    echo "vm-recovery-drill: $1" >&2
    exit 2
}

_run_cmd() {
    if ((DRY_RUN)); then
        echo "+ $*"
    else
        "$@"
    fi
}

_build_probe_media() {
    local out="$1"
    local probe_dir
    probe_dir="$(mktemp -d)"
    local probe_script="$probe_dir/probe.sh"

    cat > "$probe_script" <<'PROBE_EOF'
#!/bin/sh
# Recovery probe: deletes grub.cfg, then reinstalls bootloader

mark() {
    printf 'MAQUI_PROBE_%s_EXIT:%s\n' "$1" "$2"
}

run() {
    n=$1
    shift
    "$@" >/dev/null 2>&1
    mark "$n" "$?"
}

# Probe 1: Delete grub.cfg
run 1 maqui-install --rescue --disk /dev/vda --exec 'rm /boot/grub/grub.cfg'

# Probe 2: Reinstall bootloader
run 2 maqui-install --rescue --disk /dev/vda --reinstall-bootloader

poweroff
PROBE_EOF

    chmod 755 "$probe_script"

    _run_cmd xorriso -as mkisofs -V MAQUI_PROBE -R -J -o "$out" "$probe_dir"
    rm -rf "$probe_dir"
}

cmd_run() {
    local cmd=""
    while [ $# -gt 0 ]; do
        case "$1" in
            run) cmd="run"; shift ;;
            --dry-run) DRY_RUN=1; shift ;;
            --iso) ISO="${2:-}"; shift 2 ;;
            --firmware) FIRMWARE="${2:-}"; shift 2 ;;
            --answers) ANSWERS_DIR="${2:-}"; shift 2 ;;
            --evidence) EVIDENCE_DIR="${2:-}"; shift 2 ;;
            --disk) DISK_IMAGE="${2:-}"; shift 2 ;;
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
    [[ -n "$DISK_IMAGE" ]] || _die "missing required --disk (installed disk image)"
    [[ -f "$DISK_IMAGE" ]] || _die "disk image not found: $DISK_IMAGE"

    # Step 1: Build probe media
    echo "=== Building probe media ==="
    local probe_media="$EVIDENCE_DIR/probe-media.iso"
    mkdir -p "$EVIDENCE_DIR"
    _build_probe_media "$probe_media"

    # Step 2: Boot live ISO in probe mode with installed disk attached
    echo "=== Booting live ISO in probe mode with installed disk ==="
    local probe_evidence="$EVIDENCE_DIR/probe"
    local probe_args=(
        run
        --iso "$ISO"
        --evidence "$probe_evidence"
        --expect 2
        --manifest "$probe_evidence/manifest.json"
        --firmware "$FIRMWARE"
        --probe-media "$probe_media"
        --disk "$DISK_IMAGE"
        --arch "$ARCH"
        --timeout "$TIMEOUT"
        --memory "$MEMORY"
        --cpus "$CPUS"
        --stage R2
        --odd-task "$ODD_TASK"
    )

    if ((DRY_RUN)); then
        echo "+ scripts/vm-probe.sh ${probe_args[*]}"
    else
        _run_cmd "$MQL_PROJECT_ROOT/scripts/vm-probe.sh" "${probe_args[@]}"
    fi

    # Step 3: Boot the repaired disk via vm-install.sh --skip-install
    echo "=== Booting repaired disk (R2.5 probes) ==="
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
        --odd-task "$ODD_TASK"
    )

    local disk_abs
    disk_abs="$(realpath -- "$DISK_IMAGE")"
    if ((DRY_RUN)); then
        echo "+ ln -sfn $disk_abs $boot_evidence/disk.qcow2"
        echo "+ scripts/vm-install.sh ${boot_args[*]}"
    else
        mkdir -p "$boot_evidence"
        _run_cmd ln -sfn "$disk_abs" "$boot_evidence/disk.qcow2"
        _run_cmd "$MQL_PROJECT_ROOT/scripts/vm-install.sh" "${boot_args[@]}"
    fi

    # Step 4: Emit evidence manifest
    echo "=== Emitting evidence manifest ==="
    local manifest="$EVIDENCE_DIR/manifest.json"
    local em="$MQL_PROJECT_ROOT/scripts/evidence-manifest.sh"

    if ((DRY_RUN)); then
        echo "+ $em init $manifest --kind test --stage R2 --role qualifier --arch $ARCH --odd-task $ODD_TASK"
        echo "+ $em add-input $manifest $ISO"
        echo "+ $em add-input $manifest $DISK_IMAGE"
        echo "+ $em add-input $manifest $probe_media"
        echo "+ $em add-artifact $manifest $probe_evidence/serial.log"
        echo "+ $em add-artifact $manifest $boot_evidence/boot-1/serial.log"
        echo "+ $em finalize $manifest"
    else
        _run_cmd "$em" init "$manifest" --kind test --stage R2 --role qualifier --arch "$ARCH" --odd-task "$ODD_TASK"
        _run_cmd "$em" add-input "$manifest" "$ISO"
        _run_cmd "$em" add-input "$manifest" "$DISK_IMAGE"
        _run_cmd "$em" add-input "$manifest" "$probe_media"
        _run_cmd "$em" add-artifact "$manifest" "$probe_evidence/serial.log"
        _run_cmd "$em" add-artifact "$manifest" "$boot_evidence/boot-1/serial.log"
        _run_cmd "$em" finalize "$manifest"
    fi

    echo "=== Recovery drill complete ==="
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    cmd_run "$@"
fi