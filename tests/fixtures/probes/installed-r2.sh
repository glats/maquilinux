#!/bin/sh
# R2 installed-system probe set: eight checks, each ends with its marker, then
# the guest powers off. Expected values come from expect.env next to this
# script, or from assignments the harness bundles above this line.

state_dir="${MAQUI_PROBE_STATE:-/var/lib/maqui-probe}"
mapper="${MAQUI_PROBE_MAPPER:-/dev/mapper/maqui-root}"

expect_env="$(dirname "$0")/expect.env"
# shellcheck source=/dev/null
[ -r "$expect_env" ] && . "$expect_env"

mark() {
    printf 'MAQUI_PROBE_%s_EXIT:%s\n' "$1" "$2"
}

run() {
    n=$1
    shift
    "$@" >/dev/null 2>&1
    mark "$n" "$?"
}

check_root_fs() {
    [ "$(findmnt -no FSTYPE /)" = "$FS" ]
}

check_fstab() {
    findmnt --verify
}

check_hostname() {
    # shellcheck disable=SC3028
    [ "$(hostname)" = "$HOSTNAME" ]
}

check_user() {
    id "$USER_NAME" && id -nG "$USER_NAME" | tr ' ' '\n' | grep -qx wheel
}

check_zram() {
    [ "$ZRAM" != yes ] || swapon --show=NAME --noheadings | grep -qx /dev/zram0
}

check_luks() {
    [ "$ENCRYPT" != yes ] || [ -e "$mapper" ]
}

check_dnf5() {
    dnf5 --version
}

check_boot_count() {
    file=$state_dir/boot-count
    mkdir -p "$state_dir" || return 1
    count=0
    [ -r "$file" ] && count=$(cat "$file")
    count=$((count + 1))
    echo "$count" >"$file" || return 1
    sync
    [ "$count" -le "${BOOTS:-2}" ]
}

run 1 check_root_fs
run 2 check_fstab
run 3 check_hostname
run 4 check_user
run 5 check_zram
run 6 check_luks
run 7 check_dnf5
run 8 check_boot_count

poweroff
