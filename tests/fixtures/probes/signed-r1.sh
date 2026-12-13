#!/bin/sh
# R1.6 signed-install probe set: five checks, each ends with its marker on the
# console. The probe media holds unsigned.rpm, altered.rpm, untrusted.rpm,
# trusted.rpm and public-package (one repository package name).

dir=$(dirname "$0")
fixture=maqui-upgrade-probe

mark() {
    printf 'MAQUI_PROBE_%s_EXIT:%s\n' "$1" "$2"
}

run() {
    n=$1
    shift
    "$@" >/dev/null 2>&1
    mark "$n" "$?"
}

local_install() {
    dnf5 --disable-repo='*' --setopt=localpkg_gpgcheck=1 install -y "$1"
}

refused() {
    out=$(local_install "$dir/$1" 2>&1) && return 1
    printf '%s\n' "$out" | grep -Eqi 'signature|gpg|public key|nokey|digest|checksum|corrupt' || return 1
    ! rpm -q "$fixture" >/dev/null 2>&1
}

trusted_installs() {
    local_install "$dir/trusted.rpm" && rpm -q "$fixture"
}

public_installs() {
    pkg=$(cat "$dir/public-package")
    ! rpm -q "$pkg" >/dev/null 2>&1 && dnf5 install -y "$pkg" && rpm -q "$pkg"
}

run 1 refused unsigned.rpm
run 2 refused altered.rpm
run 3 refused untrusted.rpm
run 4 trusted_installs
run 5 public_installs
