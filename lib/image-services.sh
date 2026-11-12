#!/usr/bin/env bash
# lib/image-services.sh - Boot service configuration for Maqui Linux images
#
# Enables the boot services an image should start, declaratively, from
# images/services/<init>.list. This keeps the image tooling independent of the
# init system: nothing here runs chroot or rpm, and every operation is a plain
# file operation on a rootfs directory, so it can be tested offline.
#
# The list format is one "<runlevel> <service>" pair per line; blank lines and
# '#' comments are ignored. See docs/image-services.md.

set -euo pipefail

# Guard against multiple sourcing
if [[ -n "${MQL_IMAGE_SERVICES_SOURCED:-}" ]]; then
    return 0
fi
readonly MQL_IMAGE_SERVICES_SOURCED=1

# ============================================================================
# image_services_entries [init]
# Prints "<runlevel> <service>" pairs from images/services/<init>.list, one per
# line. Blank lines and comments are skipped. A malformed line (anything but
# exactly two fields) prints an error naming the file and line and returns 1.
# ============================================================================
image_services_entries() {
    local init="${1:-${MQL_INIT:-openrc}}"
    local list_file="$MQL_PROJECT_ROOT/images/services/${init}.list"
    local line_no=0 line runlevel service rest

    if [[ ! -f "$list_file" ]]; then
        echo "image_services_entries: missing service list: images/services/${init}.list" >&2
        return 1
    fi

    while IFS= read -r line || [[ -n "$line" ]]; do
        line_no=$((line_no + 1))
        line="${line%%#*}"
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line%"${line##*[![:space:]]}"}"
        [[ -z "$line" ]] && continue

        read -r runlevel service rest <<< "$line"
        if [[ -z "$runlevel" || -z "$service" || -n "$rest" ]]; then
            echo "image_services_entries: malformed line ${line_no} in images/services/${init}.list: '${line}'" >&2
            return 1
        fi
        printf '%s %s\n' "$runlevel" "$service"
    done < "$list_file"
}

# ============================================================================
# image_services_apply <rootfs> [init]
# Enables every service listed in images/services/<init>.list inside <rootfs>.
# init defaults to ${MQL_INIT:-openrc}. Dispatches to the backend function
# image_services_apply_<init>; fails if the list file or the backend is missing.
# ============================================================================
image_services_apply() {
    local rootfs="${1:-}"
    local init="${2:-${MQL_INIT:-openrc}}"
    local list_file="$MQL_PROJECT_ROOT/images/services/${init}.list"
    local backend="image_services_apply_${init}"

    if [[ -z "$rootfs" ]]; then
        echo "image_services_apply: missing rootfs argument" >&2
        return 1
    fi

    local missing=0
    if [[ ! -f "$list_file" ]]; then
        echo "image_services_apply: missing service list: images/services/${init}.list" >&2
        missing=1
    fi
    if ! declare -F "$backend" >/dev/null 2>&1; then
        echo "image_services_apply: missing backend function: ${backend}" >&2
        missing=1
    fi
    (( missing )) && return 1

    local entries runlevel service
    entries="$(image_services_entries "$init")" || return 1
    while read -r runlevel service; do
        "$backend" "$rootfs" "$runlevel" "$service" || return 1
    done <<< "$entries"
}

# image_services_apply_openrc <rootfs> <runlevel> <service>
# Enables one OpenRC service: creates <rootfs>/etc/runlevels/<runlevel>/ and the
# relative symlink ../../init.d/<service> there. Fails if the init script is
# missing. Idempotent: a pre-existing correct link is left alone.
image_services_apply_openrc() {
    local rootfs="$1" runlevel="$2" service="$3"
    local init_script="$rootfs/etc/init.d/$service"
    local runlevel_dir="$rootfs/etc/runlevels/$runlevel"
    local link="$runlevel_dir/$service"

    if [[ ! -f "$init_script" ]]; then
        echo "image_services_apply_openrc: missing init script: ${init_script} (service '${service}')" >&2
        return 1
    fi

    mkdir -p "$runlevel_dir"

    if [[ -L "$link" ]]; then
        if [[ "$(readlink "$link")" == "../../init.d/$service" ]]; then
            return 0
        fi
        rm -f "$link"
    elif [[ -e "$link" ]]; then
        echo "image_services_apply_openrc: refusing to replace non-symlink: ${link}" >&2
        return 1
    fi

    ln -s "../../init.d/$service" "$link"
}

# ============================================================================
# image_services_verify <rootfs> [init]
# Verifies every listed service against <rootfs> via the backend function
# image_services_verify_<init>. Prints each missing or wrong entry and exits
# non-zero if any entry is absent or wrong.
# ============================================================================
image_services_verify() {
    local rootfs="${1:-}"
    local init="${2:-${MQL_INIT:-openrc}}"
    local list_file="$MQL_PROJECT_ROOT/images/services/${init}.list"
    local backend="image_services_verify_${init}"

    if [[ -z "$rootfs" ]]; then
        echo "image_services_verify: missing rootfs argument" >&2
        return 1
    fi

    local missing=0
    if [[ ! -f "$list_file" ]]; then
        echo "image_services_verify: missing service list: images/services/${init}.list" >&2
        missing=1
    fi
    if ! declare -F "$backend" >/dev/null 2>&1; then
        echo "image_services_verify: missing backend function: ${backend}" >&2
        missing=1
    fi
    (( missing )) && return 1

    local entries runlevel service rc=0
    entries="$(image_services_entries "$init")" || return 1
    while read -r runlevel service; do
        if ! "$backend" "$rootfs" "$runlevel" "$service"; then
            rc=1
        fi
    done <<< "$entries"
    return $rc
}

# image_services_verify_openrc <rootfs> <runlevel> <service>
# Returns non-zero (printing the missing/wrong entry) if the init script or the
# runlevel link for <service> is absent, or the link target is wrong.
image_services_verify_openrc() {
    local rootfs="$1" runlevel="$2" service="$3"
    local init_script="$rootfs/etc/init.d/$service"
    local link="$rootfs/etc/runlevels/$runlevel/$service"
    local bad=0

    if [[ ! -f "$init_script" ]]; then
        echo "image_services_verify_openrc: missing init script: ${init_script} (service '${service}')" >&2
        bad=1
    fi
    if [[ ! -L "$link" ]]; then
        echo "image_services_verify_openrc: missing runlevel link: ${link} (service '${service}')" >&2
        bad=1
    elif [[ "$(readlink "$link")" != "../../init.d/$service" ]]; then
        echo "image_services_verify_openrc: wrong link target: ${link} -> $(readlink "$link") (service '${service}')" >&2
        bad=1
    fi
    return $bad
}

# EOF
