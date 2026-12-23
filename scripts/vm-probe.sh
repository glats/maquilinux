#!/usr/bin/env bash
# scripts/vm-probe.sh - R1 QEMU probe harness for Maqui Linux.
#
# Boots an ISO under QEMU, parses the guest's serial marker protocol and
# records an evidence manifest. The harness is run only by the qualifier role
# on a trusted host that can run QEMU; everything else (workers, CI) exercises
# the parser and planner offline against recorded logs and a fake qemu on PATH.
#
# Subcommands:
#   parse LOG [--expect N]
#       Parse a serial log for the marker protocol. Each probe the guest runs
#       prints MAQUI_PROBE_<n>_EXIT:<code>. Prints one line per probe
#       ("probe <n> exit <code>") plus "shutdown clean|missing".
#   plan --iso ISO --evidence DIR [--arch A] [--timeout S] [--memory M]
#        [--cpus C] [--net none|user] [--firmware bios|uefi]
#        [--probe-media FILE]
#       Print the exact qemu command, one argument per line.
#   run --iso ISO --evidence DIR --expect N --manifest FILE
#       [--arch A] [--timeout S] [--memory M] [--cpus C] [--net none|user]
#       [--firmware bios|uefi] [--probe-media FILE] [--stage S]
#       [--odd-task T]
#       Execute the plan, parse the serial log and write an evidence manifest.
#
# Exit codes: 0 success, 1 guest failure, 2 usage or malformed input.
#
# The emulator binary follows lib/arch.sh: the default architecture is the
# first entry of arch_list, MQL_ARCH and --arch override it in that order. No
# disks, shares or hostfwd are ever passed to qemu. UEFI firmware comes from
# the runner-local MQL_OVMF_CODE and MQL_OVMF_VARS; a missing one is exit 2.

set -euo pipefail

# Resolve the project root: the environment (set by `mql`) wins, otherwise
# derive it from the script location.
if [[ -z "${MQL_PROJECT_ROOT:-}" ]]; then
    MQL_PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fi

# The architecture table: the emulator binary follows it. Pure data, safe to
# source under set -euo pipefail.
# shellcheck disable=SC1091
source "$MQL_PROJECT_ROOT/lib/arch.sh"

# Defaults. The marker protocol and the qemu command shape are fixed by the
# R1 probe design; these are the overridable knobs.
DEFAULT_TIMEOUT=300
DEFAULT_MEMORY=2G
DEFAULT_CPUS=2
DEFAULT_NET=none
DEFAULT_FIRMWARE=bios
DEFAULT_STAGE=R1
DEFAULT_ODD_TASK=cli-mvp/T2

usage() {
    cat >&2 <<'EOF'
Usage: vm-probe.sh <command> ...

Commands:
  parse LOG [--expect N]
      Parse a serial log for the marker protocol.
  plan --iso ISO --evidence DIR [--arch A] [--timeout S] [--memory M]
       [--cpus C] [--net none|user] [--firmware bios|uefi]
       [--probe-media FILE] [--disk IMAGE]
      Print the exact qemu command, one argument per line.
  run --iso ISO --evidence DIR --expect N --manifest FILE
      [--arch A] [--timeout S] [--memory M] [--cpus C] [--net none|user]
      [--firmware bios|uefi] [--probe-media FILE] [--disk IMAGE] [--stage S] [--odd-task T]
      Run the probe and write an evidence manifest.

UEFI needs MQL_OVMF_CODE and MQL_OVMF_VARS (runner-local).
No disks are passed by default; --disk attaches an existing image.

Exit codes: 0 success, 1 guest failure, 2 usage or malformed input.
EOF
}

# _resolve_arch <arch> - echo the canonical architecture, or return 2.
# Precedence: explicit argument, MQL_ARCH, then the first entry of arch_list.
_resolve_arch() {
    local arch="$1"
    if [[ -z "$arch" ]]; then
        arch="${MQL_ARCH:-}"
    fi
    if [[ -z "$arch" ]]; then
        local list
        list="$(arch_list)"
        arch="${list%%$'\n'*}"
    fi
    if ! arch_is_known "$arch" 2>/dev/null; then
        echo "vm-probe: unknown architecture: $arch" >&2
        return 2
    fi
    arch_canonical "$arch"
}

# _firmware_check <firmware> - validate the firmware name and, for uefi, the
# runner-local OVMF files. Returns 2 with a message on any problem.
_firmware_check() {
    case "$1" in
        bios) return 0 ;;
        uefi)
            if [[ -z "${MQL_OVMF_CODE:-}" || ! -r "$MQL_OVMF_CODE" ]]; then
                echo "vm-probe: uefi needs a readable MQL_OVMF_CODE" >&2
                return 2
            fi
            if [[ -z "${MQL_OVMF_VARS:-}" || ! -r "$MQL_OVMF_VARS" ]]; then
                echo "vm-probe: uefi needs a readable MQL_OVMF_VARS" >&2
                return 2
            fi
            ;;
        *)
            echo "vm-probe: --firmware must be bios or uefi" >&2
            return 2
            ;;
    esac
}

# _firmware_machine <firmware> - print the -machine value.
_firmware_machine() {
    if [[ "$1" == "uefi" ]]; then echo q35; else echo pc; fi
}

# _firmware_drives <firmware> <evidence> - print the pflash drive arguments
# (nothing for bios), one per line.
_firmware_drives() {
    [[ "$1" == "uefi" ]] || return 0
    printf '%s\n' \
        -drive \
        "if=pflash,format=raw,readonly=on,file=${MQL_OVMF_CODE}" \
        -drive \
        "if=pflash,format=raw,file=${2}/OVMF_VARS.fd"
}

# _firmware_prepare <firmware> <evidence> - give the guest its own writable
# copy of the OVMF variable store. A fresh copy replaces any previous one.
_firmware_prepare() {
    [[ "$1" == "uefi" ]] || return 0
    cp -f "$MQL_OVMF_VARS" "$2/OVMF_VARS.fd"
    chmod u+w "$2/OVMF_VARS.fd"
}

# _plan_args <iso> <evidence> <arch> <timeout> <memory> <cpus> <net>
#            <firmware> <probe-media> <disk>
# Print the qemu command, one argument per line.
_plan_args() {
    local iso="$1" evidence="$2" arch="$3" timeout="$4" memory="$5" cpus="$6" net="$7"
    local firmware="$8" probe_media="$9" disk="${10:-}"
    local qemu serial machine
    qemu="$(arch_qemu_system "$arch")" || return 2
    machine="$(_firmware_machine "$firmware")"
    serial="file:${evidence}/serial.log"
    printf '%s\n' \
        timeout \
        --signal=TERM \
        --kill-after=5s \
        "${timeout}s" \
        "$qemu" \
        -no-user-config \
        -machine \
        "$machine" \
        -accel \
        kvm \
        -m \
        "$memory" \
        -smp \
        "$cpus"
    _firmware_drives "$firmware" "$evidence"
    printf '%s\n' \
        -cdrom \
        "$iso"
    if [[ -n "$probe_media" ]]; then
        printf '%s\n' \
            -drive \
            "file=${probe_media},media=cdrom,readonly=on" \
            -smbios \
            type=1,serial=MAQUI_QA_PROBE
    fi
    if [[ -n "$disk" ]]; then
        printf '%s\n' \
            -drive \
            "file=${disk},if=virtio"
    fi
    printf '%s\n' \
        -boot \
        order=d \
        -display \
        none \
        -monitor \
        none \
        -serial \
        "$serial" \
        -nic \
        "$net" \
        -no-reboot
}

# _parse_serial <logfile>
# Parse the marker protocol. Populates the indexed arrays PROBE_SEEN and
# PROBE_CODE (keyed by probe number), plus SHUTDOWN_CLEAN (0/1), MALFORMED
# (0/1) and MALFORMED_PROBE. Never depends on a specific failure message: only
# the marker's numeric exit code and the clean-shutdown line are read.
_parse_serial() {
    local logfile="$1"
    PROBE_SEEN=()
    PROBE_CODE=()
    SHUTDOWN_CLEAN=0
    MALFORMED=0
    MALFORMED_PROBE=""

    if [[ ! -f "$logfile" ]]; then
        echo "vm-probe: no such serial log: $logfile" >&2
        return 2
    fi

    local line n code
    # Strip CRLF in one pass so both LF and CRLF logs parse identically.
    while IFS= read -r line; do
        if [[ "$line" == *"reboot: Power down"* ]]; then
            SHUTDOWN_CLEAN=1
        fi
        # A valid result: the marker followed by a numeric code that stands
        # alone or ends the line (output may precede it).
        if [[ "$line" =~ MAQUI_PROBE_([0-9]+)_EXIT:([0-9]+)[[:space:]]*$ ]]; then
            n="${BASH_REMATCH[1]}"
            code="${BASH_REMATCH[2]}"
            PROBE_SEEN[n]=1
            PROBE_CODE[n]="$code"
            continue
        fi
        # A marker that starts a line but carries no numeric code is malformed,
        # not a hang. The echoed command line (e.g. "echo MAQUI_PROBE_1_EXIT:$?")
        # does not start with the marker, so it is simply ignored here.
        if [[ "$line" =~ ^[[:space:]]*MAQUI_PROBE_([0-9]+)_EXIT: ]]; then
            MALFORMED=1
            MALFORMED_PROBE="${BASH_REMATCH[1]}"
        fi
    done < <(tr -d '\r' < "$logfile")
    return 0
}

# _emit_parse - print the parse result (one line per found probe, plus the
# shutdown line). Probes are printed in numeric order.
_emit_parse() {
    local n
    for n in $(seq 1 "${#PROBE_SEEN[@]}"); do
        if [[ "${PROBE_SEEN[$n]:-0}" == "1" ]]; then
            printf 'probe %s exit %s\n' "$n" "${PROBE_CODE[$n]}"
        fi
    done
    if [[ "$SHUTDOWN_CLEAN" == "1" ]]; then
        printf 'shutdown clean\n'
    else
        printf 'shutdown missing\n'
    fi
}

cmd_parse() {
    local logfile="" expect=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --expect) expect="${2:-}"; shift 2 ;;
            --*)
                echo "vm-probe: unknown option: $1" >&2
                return 2
                ;;
            *)
                if [[ -z "$logfile" ]]; then
                    logfile="$1"
                else
                    echo "vm-probe: unexpected argument: $1" >&2
                    return 2
                fi
                shift
                ;;
        esac
    done

    [[ -n "$logfile" ]] || { echo "vm-probe: parse requires LOG" >&2; return 2; }
    [[ "$expect" =~ ^[0-9]+$ ]] || { echo "vm-probe: parse requires a numeric --expect" >&2; return 2; }

    _parse_serial "$logfile" || return $?

    _emit_parse

    if [[ "$MALFORMED" == "1" ]]; then
        echo "vm-probe: malformed marker on probe $MALFORMED_PROBE" >&2
        return 2
    fi

    local n
    for n in $(seq 1 "$expect"); do
        if [[ "${PROBE_SEEN[$n]:-0}" != "1" ]]; then
            return 1
        fi
        if [[ "${PROBE_CODE[$n]}" != "0" ]]; then
            return 1
        fi
    done

    if [[ "$SHUTDOWN_CLEAN" != "1" ]]; then
        return 1
    fi
    return 0
}

# _common_opts - parse the options shared by plan and run into the given
# variables. Usage: _common_opts iso evidence arch timeout memory cpus net --
# followed by the remaining args.
_parse_common() {
    iso="" evidence="" arch="" timeout="$DEFAULT_TIMEOUT" memory="$DEFAULT_MEMORY" \
        cpus="$DEFAULT_CPUS" net="$DEFAULT_NET" firmware="$DEFAULT_FIRMWARE" probe_media="" disk=""
    local saw_iso="" saw_evidence=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --iso) iso="${2:-}"; saw_iso=1; shift 2 ;;
            --evidence) evidence="${2:-}"; saw_evidence=1; shift 2 ;;
            --arch) arch="${2:-}"; shift 2 ;;
            --timeout) timeout="${2:-}"; shift 2 ;;
            --memory) memory="${2:-}"; shift 2 ;;
            --cpus) cpus="${2:-}"; shift 2 ;;
            --net) net="${2:-}"; shift 2 ;;
            --firmware) firmware="${2:-}"; shift 2 ;;
            --probe-media) probe_media="${2:-}"; shift 2 ;;
            --disk) disk="${2:-}"; shift 2 ;;
            --*)
                echo "vm-probe: unknown option: $1" >&2
                return 2
                ;;
            *)
                echo "vm-probe: unexpected argument: $1" >&2
                return 2
                ;;
        esac
    done

    [[ -n "$saw_iso" ]] || { echo "vm-probe: missing required --iso" >&2; return 2; }
    [[ -n "$saw_evidence" ]] || { echo "vm-probe: missing required --evidence" >&2; return 2; }
    [[ "$timeout" =~ ^[0-9]+$ ]] || { echo "vm-probe: --timeout must be a number of seconds" >&2; return 2; }
    [[ "$net" == "none" || "$net" == "user" ]] || { echo "vm-probe: --net must be none or user" >&2; return 2; }
    _firmware_check "$firmware" || return 2

    local resolved
    resolved="$(_resolve_arch "$arch")" || return 2
    arch="$resolved"
    return 0
}

cmd_plan() {
    local iso evidence arch timeout memory cpus net firmware probe_media disk
    _parse_common "$@" || return $?
    _plan_args "$iso" "$evidence" "$arch" "$timeout" "$memory" "$cpus" "$net" "$firmware" "$probe_media" "$disk"
}

cmd_run() {
    local iso="" evidence="" arch="" timeout="$DEFAULT_TIMEOUT" memory="$DEFAULT_MEMORY" \
        cpus="$DEFAULT_CPUS" net="$DEFAULT_NET" expect="" manifest="" \
        firmware="$DEFAULT_FIRMWARE" probe_media="" stage="$DEFAULT_STAGE" \
        odd_task="$DEFAULT_ODD_TASK" disk=""
    local saw_iso="" saw_evidence=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --iso) iso="${2:-}"; saw_iso=1; shift 2 ;;
            --evidence) evidence="${2:-}"; saw_evidence=1; shift 2 ;;
            --arch) arch="${2:-}"; shift 2 ;;
            --timeout) timeout="${2:-}"; shift 2 ;;
            --memory) memory="${2:-}"; shift 2 ;;
            --cpus) cpus="${2:-}"; shift 2 ;;
            --net) net="${2:-}"; shift 2 ;;
            --firmware) firmware="${2:-}"; shift 2 ;;
            --probe-media) probe_media="${2:-}"; shift 2 ;;
            --disk) disk="${2:-}"; shift 2 ;;
            --stage) stage="${2:-}"; shift 2 ;;
            --odd-task) odd_task="${2:-}"; shift 2 ;;
            --expect) expect="${2:-}"; shift 2 ;;
            --manifest) manifest="${2:-}"; shift 2 ;;
            --*)
                echo "vm-probe: unknown option: $1" >&2
                return 2
                ;;
            *)
                echo "vm-probe: unexpected argument: $1" >&2
                return 2
                ;;
        esac
    done

    [[ -n "$saw_iso" ]] || { echo "vm-probe: missing required --iso" >&2; return 2; }
    [[ -n "$saw_evidence" ]] || { echo "vm-probe: missing required --evidence" >&2; return 2; }
    [[ -n "$expect" ]] || { echo "vm-probe: missing required --expect" >&2; return 2; }
    [[ -n "$manifest" ]] || { echo "vm-probe: missing required --manifest" >&2; return 2; }
    [[ "$expect" =~ ^[0-9]+$ ]] || { echo "vm-probe: --expect must be a number" >&2; return 2; }
    [[ "$timeout" =~ ^[0-9]+$ ]] || { echo "vm-probe: --timeout must be a number of seconds" >&2; return 2; }
    [[ "$net" == "none" || "$net" == "user" ]] || { echo "vm-probe: --net must be none or user" >&2; return 2; }
    _firmware_check "$firmware" || return 2

    local resolved
    resolved="$(_resolve_arch "$arch")" || return 2
    arch="$resolved"

    mkdir -p "$evidence"
    _firmware_prepare "$firmware" "$evidence"

    # Build the plan and execute it. The exit status of `timeout` is the qemu
    # exit status; 124 means timeout, which is never success.
    local -a args
    mapfile -t args < <(_plan_args "$iso" "$evidence" "$arch" "$timeout" "$memory" "$cpus" "$net" "$firmware" "$probe_media" "$disk")

    local qemu_exit
    set +e
    "${args[@]}"
    qemu_exit=$?
    set -e

    local serial_log="$evidence/serial.log"
    _parse_serial "$serial_log" || return $?

    local em="$MQL_PROJECT_ROOT/scripts/evidence-manifest.sh"
    local plan_cmd
    plan_cmd="$(printf '%s ' "${args[@]}")"
    plan_cmd="${plan_cmd% }"

    "$em" init "$manifest" --kind test --stage "$stage" --role qualifier --arch "$arch" --odd-task "$odd_task"
    "$em" add-input "$manifest" "$iso"
    if [[ -n "$probe_media" ]]; then
        "$em" add-input "$manifest" "$probe_media"
    fi
    if [[ -n "$disk" ]]; then
        "$em" add-input "$manifest" "$disk"
    fi
    "$em" add-artifact "$manifest" "$serial_log"
    "$em" add-check "$manifest" qemu-exit "$qemu_exit" --command "$plan_cmd"

    local n code
    for n in $(seq 1 "$expect"); do
        if [[ "${PROBE_SEEN[$n]:-0}" == "1" ]]; then
            code="${PROBE_CODE[$n]}"
        else
            code=1
        fi
        "$em" add-check "$manifest" "probe-$n" "$code" --command "MAQUI_PROBE_${n}_EXIT"
    done

    local shutdown_exit=1
    if [[ "$SHUTDOWN_CLEAN" == "1" ]]; then
        shutdown_exit=0
    fi
    "$em" add-check "$manifest" shutdown "$shutdown_exit" --command "reboot: Power down"

    "$em" finalize "$manifest"

    # The overall result mirrors the manifest: pass only when qemu exited 0,
    # every expected probe is present with exit 0 and shutdown is clean.
    if [[ "$qemu_exit" -eq 0 && "$SHUTDOWN_CLEAN" == "1" ]]; then
        for n in $(seq 1 "$expect"); do
            if [[ "${PROBE_SEEN[$n]:-0}" != "1" || "${PROBE_CODE[$n]}" != "0" ]]; then
                return 1
            fi
        done
        return 0
    fi
    return 1
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    cmd="${1:-}"
    shift || true

    case "$cmd" in
        parse)
            cmd_parse "$@"
            ;;
        plan)
            cmd_plan "$@"
            ;;
        run)
            cmd_run "$@"
            ;;
        help|-h|--help)
            usage
            exit 0
            ;;
        *)
            usage
            exit 2
            ;;
    esac
fi
