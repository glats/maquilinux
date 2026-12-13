#!/usr/bin/env bash
# scripts/vm-install.sh - R2 QEMU install harness for Maqui Linux.
#
# Installs a built live ISO onto a blank virtual disk with the unattended
# installer, then boots the installed disk and checks the guest's probe
# markers. Run only by the qualifier role against disposable QEMU guests; the
# answers media and the passphrase it may carry are throwaway test data.
#
# Usage:
#   vm-install.sh run --iso ISO --firmware bios|uefi --answers DIR
#       --evidence DIR [--disk-size 20G] [--net none|user] [--boots N]
#       [--skip-install] [--manifest FILE] [--timeout S] [--memory M]
#       [--cpus C] [--arch A] [--odd-task T] [--max-boots N]
#
# Exit codes: 0 success, 1 guest failure, 2 usage or malformed input.
# See docs/vm-install.md.

set -euo pipefail

if [[ -z "${MQL_PROJECT_ROOT:-}" ]]; then
    MQL_PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fi

# shellcheck disable=SC1091
source "$MQL_PROJECT_ROOT/scripts/vm-probe.sh"

PROBE_SH="$MQL_PROJECT_ROOT/scripts/vm-probe.sh"
EM="$MQL_PROJECT_ROOT/scripts/evidence-manifest.sh"
DEFAULT_PROBE="$MQL_PROJECT_ROOT/tests/fixtures/probes/installed-r2.sh"

INSTALL_TIMEOUT=600
INSTALL_DISK_SIZE=20G
INSTALL_BOOTS=2
KERNEL_APPEND_TAIL="rd.live.image console=tty0 console=ttyS0,115200 maqui.autoinstall"

READER_PID=""

usage() {
    cat >&2 <<'EOF'
Usage: vm-install.sh run --iso ISO --firmware bios|uefi --answers DIR
           --evidence DIR [--disk-size 20G] [--net none|user] [--boots N]
           [--skip-install] [--manifest FILE] [--timeout S] [--memory M]
           [--cpus C] [--arch A] [--odd-task T] [--max-boots N]

Install the ISO onto a blank qcow2 disk, then boot the disk N times.
UEFI needs MQL_OVMF_CODE and MQL_OVMF_VARS (runner-local).

Exit codes: 0 success, 1 guest failure, 2 usage or malformed input.
EOF
}

_die() {
    echo "vm-install: $1" >&2
    exit 2
}

# _conf_value <file> <key> <default> - the last KEY=value of an install.conf.
_conf_value() {
    local line val="" found=0
    while IFS= read -r line; do
        if [[ "$line" =~ ^[[:space:]]*"$2"=(.*)$ ]]; then
            val="${BASH_REMATCH[1]}"
            found=1
        fi
    done < "$1"
    if ((!found)); then
        printf '%s' "$3"
        return 0
    fi
    val="${val%"${val##*[![:space:]]}"}"
    if [[ ${#val} -ge 2 && "$val" == \"*\" ]]; then
        val="${val:1:${#val}-2}"
    fi
    printf '%s' "$val"
}

# _throwaway_hash - a SHA-512 crypt hash of a random password nobody sees.
_throwaway_hash() {
    local pw
    pw="$(openssl rand -base64 18)"
    openssl passwd -6 -stdin <<< "$pw"
}

# _prepare_answers <src> <dest> <boots> - build the evidence copy of the
# answers: placeholders replaced, the throwaway passphrase, the expected
# values and the bundled installed-system probe.
_prepare_answers() {
    local src="$1" dest="$2" boots="$3"
    local conf="$dest/install.conf"

    rm -rf "$dest"
    mkdir -p "$dest"
    cp -R "$src/." "$dest/"

    local text root_hash user_hash
    root_hash="$(_throwaway_hash)"
    user_hash="$(_throwaway_hash)"
    text="$(cat "$conf")"
    text="${text//@@ROOT_HASH@@/$root_hash}"
    text="${text//@@USER_HASH@@/$user_hash}"
    printf '%s\n' "$text" > "$conf"

    if [[ "$(_conf_value "$conf" ENCRYPT no)" == yes && ! -s "$dest/luks.pass" ]]; then
        (
            umask 077
            openssl rand -hex 16 | tr -d '\n' > "$dest/luks.pass"
        )
    fi
    [[ -e "$dest/luks.pass" ]] && chmod 600 "$dest/luks.pass"

    {
        printf 'FS=%s\n' "$(_conf_value "$conf" FS ext4)"
        printf 'HOSTNAME=%s\n' "$(_conf_value "$conf" HOSTNAME maqui)"
        printf 'USER_NAME=%s\n' "$(_conf_value "$conf" USER_NAME "")"
        printf 'ZRAM=%s\n' "$(_conf_value "$conf" ZRAM yes)"
        printf 'ENCRYPT=%s\n' "$(_conf_value "$conf" ENCRYPT no)"
        printf 'BOOTS=%s\n' "$boots"
    } > "$dest/expect.env"

    if [[ ! -f "$dest/probe.sh" ]]; then
        {
            sed -n 1p "$DEFAULT_PROBE"
            cat "$dest/expect.env"
            sed 1d "$DEFAULT_PROBE"
        } > "$dest/probe.sh"
    fi
    chmod 755 "$dest/probe.sh"
}

# _kernel_cmdline <volume-id>
_kernel_cmdline() {
    printf 'root=live:CDLABEL=%s %s' "$1" "$KERNEL_APPEND_TAIL"
}

# _common_head <arch> <timeout> <memory> <cpus> <firmware> <evidence>
# The qemu prefix shared by every phase, one argument per line.
_common_head() {
    local arch="$1" tmo="$2" memory="$3" cpus="$4" firmware="$5" evidence="$6"
    printf '%s\n' \
        timeout \
        --signal=TERM \
        --kill-after=5s \
        "${tmo}s" \
        "$(arch_qemu_system "$arch")" \
        -no-user-config \
        -machine \
        "$(_firmware_machine "$firmware")" \
        -accel \
        kvm \
        -m \
        "$memory" \
        -smp \
        "$cpus"
    _firmware_drives "$firmware" "$evidence"
}

# _common_tail <serial> <net>
_common_tail() {
    printf '%s\n' \
        -display \
        none \
        -monitor \
        none \
        -serial \
        "$1" \
        -nic \
        "$2" \
        -no-reboot
}

# _luks_reader <phase dir> <passphrase file>
# Copies serial.out to serial.log and types the passphrase into serial.in each
# time a new line mentions it. Ends when qemu closes serial.out.
_luks_reader() {
    local dir="$1" pass="$2" answered=0 seen cat_pid
    cat "$dir/serial.out" >> "$dir/serial.log" &
    cat_pid=$!
    trap 'kill "$cat_pid" 2>/dev/null; exit 0' TERM
    exec 4<> "$dir/serial.in"
    while kill -0 "$cat_pid" 2> /dev/null; do
        seen="$(grep -aic passphrase "$dir/serial.log" || true)"
        while ((answered < seen)); do
            cat "$pass" >&4
            printf '\n' >&4
            answered=$((answered + 1))
        done
        sleep 0.2
    done
}

_stop_reader() {
    [[ -n "$READER_PID" ]] || return 0
    for _ in $(seq 1 50); do
        kill -0 "$READER_PID" 2> /dev/null || break
        sleep 0.1
    done
    kill "$READER_PID" 2> /dev/null || true
    wait "$READER_PID" 2> /dev/null || true
    READER_PID=""
}

trap '_stop_reader' EXIT

# _exec_phase <phase> <dir> <expect> <luks pass or empty> <qemu args...>
# Run one qemu phase, check its serial log and record the result. Sets
# PHASE_OK to 1 when everything passed.
_exec_phase() {
    local phase="$1" dir="$2" expect="$3" pass="$4"
    shift 4
    local -a args=("$@")
    local qemu_exit

    mkdir -p "$dir"
    if [[ -n "$pass" ]]; then
        rm -f "$dir/serial.in" "$dir/serial.out"
        mkfifo "$dir/serial.in" "$dir/serial.out"
        : > "$dir/serial.log"
        _luks_reader "$dir" "$pass" &
        READER_PID=$!
    fi

    set +e
    "${args[@]}"
    qemu_exit=$?
    set -e

    if [[ -n "$pass" ]]; then
        _stop_reader
        rm -f "$dir/serial.in" "$dir/serial.out"
    fi

    local log="$dir/serial.log"
    local plan_cmd
    plan_cmd="$(printf '%s ' "${args[@]}")"
    plan_cmd="${plan_cmd% }"

    local parsed=""
    if [[ -f "$log" ]]; then
        parsed="$("$PROBE_SH" parse "$log" --expect "$expect" 2> /dev/null || true)"
        "$EM" add-artifact "$MANIFEST" "$log" --name "${phase}-serial.log"
    fi

    "$EM" add-check "$MANIFEST" "${phase}-qemu-exit" "$qemu_exit" --command "$plan_cmd"

    PHASE_OK=1
    ((qemu_exit == 0)) || PHASE_OK=0

    local n code line
    for n in $(seq 1 "$expect"); do
        code=1
        while IFS= read -r line; do
            if [[ "$line" == "probe $n exit "* ]]; then
                code="${line##* }"
            fi
        done <<< "$parsed"
        "$EM" add-check "$MANIFEST" "${phase}-probe-${n}" "$code" --command "MAQUI_PROBE_${n}_EXIT"
        [[ "$code" == 0 ]] || PHASE_OK=0
    done

    local shutdown=1
    if grep -qx 'shutdown clean' <<< "$parsed"; then
        shutdown=0
    fi
    "$EM" add-check "$MANIFEST" "${phase}-shutdown" "$shutdown" --command "reboot: Power down"
    ((shutdown == 0)) || PHASE_OK=0

    if ((PHASE_OK)); then
        echo "vm-install: $phase ok"
    else
        echo "vm-install: $phase FAILED (qemu exit $qemu_exit)" >&2
    fi
}

cmd_run() {
    local iso="" firmware="" answers="" evidence="" disk_size="$INSTALL_DISK_SIZE" \
        net="$DEFAULT_NET" boots="$INSTALL_BOOTS" skip_install=0 manifest="" \
        tmo="$INSTALL_TIMEOUT" memory="$DEFAULT_MEMORY" cpus="$DEFAULT_CPUS" arch="" \
        odd_task=master-plan/R2.6 max_boots=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --iso) iso="${2:-}"; shift 2 ;;
            --firmware) firmware="${2:-}"; shift 2 ;;
            --answers) answers="${2:-}"; shift 2 ;;
            --evidence) evidence="${2:-}"; shift 2 ;;
            --disk-size) disk_size="${2:-}"; shift 2 ;;
            --net) net="${2:-}"; shift 2 ;;
            --boots) boots="${2:-}"; shift 2 ;;
            --skip-install) skip_install=1; shift ;;
            --manifest) manifest="${2:-}"; shift 2 ;;
            --timeout) tmo="${2:-}"; shift 2 ;;
            --memory) memory="${2:-}"; shift 2 ;;
            --cpus) cpus="${2:-}"; shift 2 ;;
            --arch) arch="${2:-}"; shift 2 ;;
            --odd-task) odd_task="${2:-}"; shift 2 ;;
            --max-boots) max_boots="${2:-}"; shift 2 ;;
            *) _die "unknown argument: $1" ;;
        esac
    done

    [[ -n "$iso" ]] || _die "missing required --iso"
    [[ -n "$firmware" ]] || _die "missing required --firmware"
    [[ -n "$answers" ]] || _die "missing required --answers"
    [[ -n "$evidence" ]] || _die "missing required --evidence"
    [[ -r "$iso" ]] || _die "no such iso: $iso"
    [[ -f "$answers/install.conf" ]] || _die "answers dir needs install.conf: $answers"
    [[ -r "$answers/expect" ]] || _die "answers dir needs an expect file: $answers"
    local expect
    expect="$(tr -d '[:space:]' < "$answers/expect")"
    [[ "$expect" =~ ^[0-9]+$ && "$expect" -ge 1 ]] || _die "expect file must hold the probe count"
    [[ "$disk_size" =~ ^[0-9]+[KMGT]?$ ]] || _die "--disk-size must look like 20G"
    [[ "$boots" =~ ^[0-9]+$ && "$boots" -ge 1 ]] || _die "--boots must be a positive number"
    [[ "$tmo" =~ ^[0-9]+$ ]] || _die "--timeout must be a number of seconds"
    : "${max_boots:=$boots}"
    [[ "$max_boots" =~ ^[0-9]+$ && "$max_boots" -ge "$boots" ]] || _die "--max-boots must be a number not below --boots"
    [[ "$net" == none || "$net" == user ]] || _die "--net must be none or user"
    _firmware_check "$firmware" || exit 2
    arch="$(_resolve_arch "$arch")" || exit 2

    local disk="$evidence/disk.qcow2"
    if ((skip_install)) && [[ ! -f "$disk" ]]; then
        _die "--skip-install needs an existing disk: $disk"
    fi

    MANIFEST="${manifest:-$evidence/manifest.json}"
    mkdir -p "$evidence"
    if ((!skip_install)) || [[ ! -e "$evidence/OVMF_VARS.fd" ]]; then
        _firmware_prepare "$firmware" "$evidence"
    fi

    local adir="$evidence/answers"
    if ((!skip_install)) || [[ ! -f "$adir/install.conf" ]]; then
        _prepare_answers "$answers" "$adir" "$max_boots"
    fi
    local encrypt pass=""
    encrypt="$(_conf_value "$adir/install.conf" ENCRYPT no)"
    if [[ "$encrypt" == yes ]]; then
        pass="$adir/luks.pass"
        [[ -s "$pass" ]] || _die "ENCRYPT=yes but no passphrase file in $adir"
    fi

    "$EM" init "$MANIFEST" --kind test --stage R2 --role qualifier --arch "$arch" \
        --odd-task "$odd_task"
    "$EM" add-input "$MANIFEST" "$iso"

    local failed=0
    local -a args

    if ((!skip_install)); then
        local volid
        rm -f "$disk" "$evidence/vmlinuz" "$evidence/initramfs.img" "$evidence/answers.iso"
        qemu-img create -f qcow2 "$disk" "$disk_size"
        xorriso -as mkisofs -V MAQUI_ANSWERS -R -J -o "$evidence/answers.iso" "$adir"
        xorriso -osirrox on -indev "$iso" \
            -extract /boot/vmlinuz "$evidence/vmlinuz" \
            -extract /boot/initramfs.img "$evidence/initramfs.img"
        volid="$(xorriso -indev "$iso" -pvd_info 2> /dev/null | sed -n 's/^Volume Id *: *//p')"
        [[ -n "$volid" ]] || _die "cannot read the volume id of $iso"

        mapfile -t args < <(
            _common_head "$arch" "$tmo" "$memory" "$cpus" "$firmware" "$evidence"
            printf '%s\n' \
                -kernel "$evidence/vmlinuz" \
                -initrd "$evidence/initramfs.img" \
                -append "$(_kernel_cmdline "$volid")" \
                -drive "file=${iso},media=cdrom,readonly=on" \
                -drive "file=${evidence}/answers.iso,media=cdrom,readonly=on" \
                -drive "file=${disk},if=virtio"
            _common_tail "file:${evidence}/install/serial.log" "$net"
        )
        mkdir -p "$evidence/install"
        _exec_phase install "$evidence/install" 1 "" "${args[@]}"
        ((PHASE_OK)) || failed=1
    fi

    local k
    for ((k = 1; k <= boots && !failed; k++)); do
        local serial="file:${evidence}/boot-${k}/serial.log"
        [[ -n "$pass" ]] && serial="pipe:${evidence}/boot-${k}/serial"
        mapfile -t args < <(
            _common_head "$arch" "$tmo" "$memory" "$cpus" "$firmware" "$evidence"
            printf '%s\n' \
                -drive "file=${disk},if=virtio" \
                -boot order=c
            _common_tail "$serial" "$net"
        )
        _exec_phase "boot-${k}" "$evidence/boot-${k}" "$expect" "$pass" "${args[@]}"
        ((PHASE_OK)) || failed=1
    done

    "$EM" finalize "$MANIFEST"
    ((!failed))
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    cmd="${1:-}"
    shift || true
    case "$cmd" in
        run)
            cmd_run "$@"
            ;;
        help | -h | --help)
            usage
            exit 0
            ;;
        *)
            usage
            exit 2
            ;;
    esac
fi
