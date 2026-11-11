#!/usr/bin/env bash
# lib/arch.sh - The architecture table of Maqui Linux.
#
# Every architecture fact the project needs lives in one row per
# architecture: the GNU triplet, the multilib partner, the repository
# directory, the QEMU system binary and the supported firmware. No other
# place in the tree may hard-code these values.
#
# ROW FORMAT
#
#   <arch>|<triplet>|<multilib partner>|<repo dir>|<qemu system>|<firmware>
#
# The fields are positional and separated by a pipe. The firmware field
# holds space-separated firmware types ("bios uefi"). The multilib partner
# is empty when an architecture has no partner.
#
# HOW A FORK ADDS A ROW
#
# A fork adds one line to MQL_ARCH_ROWS below, or - without editing this
# file - one line to the MQL_ARCH_EXTRA_ROWS environment variable, which
# holds rows in the format above, one per line:
#
#   export MQL_ARCH_EXTRA_ROWS='aarch64|aarch64-linux-gnu||aarch64|qemu-system-aarch64|bios uefi'
#
# The extra rows are appended after the official ones, so arch_list keeps
# the official order and lists the fork architecture last. Every getter
# (arch_triplet, arch_multilib_partner, arch_repo_dir, arch_qemu_system,
# arch_firmware) and the alias table follow from the rows, so one row is
# all a fork needs to add an architecture.
#
# The official architectures are x86_64 and i686. i686 is the 32 bit
# compatibility side of x86_64, not a separate edition: it is the multilib
# partner of x86_64 and its repository directory stays "i686" even though
# its GNU triplet is the i386 one.
#
# API
#
#   arch_list                     official architectures, one per line
#   arch_is_known <arch>          exit 0 when the architecture is known
#   arch_canonical <arch>         canonical name (i386 -> i686)
#   arch_triplet <arch>           GNU triplet (x86_64 -> x86_64-linux-gnu)
#   arch_multilib_partner <arch>  multilib partner, empty when there is none
#   arch_repo_dir <arch>          repository directory name
#   arch_qemu_system <arch>       QEMU system emulator binary name
#   arch_firmware <arch>          space-separated firmware types
#
# An unknown architecture prints "arch: unknown architecture: <arch>" on
# stderr and returns 2. arch_is_known is a predicate: it returns 1 for an
# unknown architecture.
#
# The file is pure data: sourcing it prints nothing, changes no shell
# option of the caller and runs no external command. It is safe to use
# under "set -euo pipefail".

# Guard against multiple sourcing
if [[ -n "${MQL_ARCH_SOURCED:-}" ]]; then
    return 0
fi
readonly MQL_ARCH_SOURCED=1

# The architecture table: one row per architecture, in the official order.
readonly -a MQL_ARCH_ROWS=(
    'x86_64|x86_64-linux-gnu|i686|x86_64|qemu-system-x86_64|bios uefi'
    'i686|i386-linux-gnu|x86_64|i686|qemu-system-i386|bios'
)

# Accepted spellings that are not rows of their own: <alias>=<canonical>.
readonly -a MQL_ARCH_ALIASES=(
    'i386=i686'
)

# _arch_table - every row of the table, the official rows first.
_arch_table() {
    printf '%s\n' "${MQL_ARCH_ROWS[@]}"
    if [[ -n "${MQL_ARCH_EXTRA_ROWS:-}" ]]; then
        printf '%s\n' "$MQL_ARCH_EXTRA_ROWS"
    fi
}

# _arch_unknown <arch> - the diagnostic of an unknown architecture.
_arch_unknown() {
    printf 'arch: unknown architecture: %s\n' "$1" >&2
}

# arch_list - the architectures of the table, one per line, in table order.
arch_list() {
    local row
    while IFS= read -r row; do
        if [[ -n "$row" ]]; then
            printf '%s\n' "${row%%|*}"
        fi
    done < <(_arch_table)
}

# arch_canonical <arch> - the canonical name of an architecture.
# i386 is an accepted spelling of i686.
arch_canonical() {
    local arch="${1-}" row alias name target
    while IFS= read -r row; do
        name="${row%%|*}"
        if [[ "$name" == "$arch" ]]; then
            printf '%s\n' "$name"
            return 0
        fi
    done < <(_arch_table)
    for alias in "${MQL_ARCH_ALIASES[@]}"; do
        name="${alias%%=*}"
        target="${alias#*=}"
        if [[ "$name" == "$arch" ]]; then
            printf '%s\n' "$target"
            return 0
        fi
    done
    _arch_unknown "$arch"
    return 2
}

# arch_is_known <arch> - exit 0 when the architecture is known.
arch_is_known() {
    if arch_canonical "${1-}" >/dev/null; then
        return 0
    fi
    return 1
}

# _arch_field <arch> <field> - one field of the row of an architecture.
# Fields: 1 triplet, 2 multilib partner, 3 repository directory,
# 4 QEMU system binary, 5 firmware.
_arch_field() {
    local arch="${1-}" index="${2-}"
    local canonical row name t p r q fw value
    canonical="$(arch_canonical "$arch")" || return 2
    while IFS= read -r row; do
        [[ -n "$row" ]] || continue
        name="${row%%|*}"
        if [[ "$name" != "$canonical" ]]; then
            continue
        fi
        IFS='|' read -r _ t p r q fw <<< "$row"
        case "$index" in
            1) value="$t" ;;
            2) value="$p" ;;
            3) value="$r" ;;
            4) value="$q" ;;
            5) value="$fw" ;;
            *) return 2 ;;
        esac
        if [[ -n "$value" ]]; then
            printf '%s\n' "$value"
        fi
        return 0
    done < <(_arch_table)
    return 2
}

# arch_triplet <arch> - the GNU triplet of an architecture.
arch_triplet() {
    _arch_field "${1-}" 1
}

# arch_multilib_partner <arch> - the multilib partner, empty when there is none.
arch_multilib_partner() {
    _arch_field "${1-}" 2
}

# arch_repo_dir <arch> - the repository directory of an architecture.
arch_repo_dir() {
    _arch_field "${1-}" 3
}

# arch_qemu_system <arch> - the QEMU system emulator binary of an architecture.
arch_qemu_system() {
    _arch_field "${1-}" 4
}

# arch_firmware <arch> - the firmware types of an architecture.
arch_firmware() {
    _arch_field "${1-}" 5
}
