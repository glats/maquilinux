#!/bin/sh
# R1 live probe set: six checks, each ends with its marker on the console.

repo_host=repo.maquilinux.org

mark() {
    printf 'MAQUI_PROBE_%s_EXIT:%s\n' "$1" "$2"
}

run() {
    n=$1
    shift
    "$@" >/dev/null 2>&1
    mark "$n" "$?"
}

check_root() {
    [ "$(id -u)" = 0 ]
}

check_kernel() {
    [ -n "$(uname -r)" ]
}

check_dhcpcd() {
    rc-status default | grep -Eq 'dhcpcd.*started'
}

check_route() {
    i=0
    while [ "$i" -lt 30 ]; do
        ip -4 route | grep -q '^default' && return 0
        sleep 1
        i=$((i + 1))
    done
    return 1
}

check_dns() {
    getent hosts "$repo_host"
}

check_repo() {
    repomd=$(curl -fsS "https://$repo_host/linux/maquilinux/26.4/x86_64/stable/repodata/repomd.xml") || return 1
    printf '%s\n' "$repomd" | grep -q '<repomd' || return 1
    printf '%s\n' "$repomd" | grep -q 'primary'
}

run 1 check_root
run 2 check_kernel
run 3 check_dhcpcd
run 4 check_route
run 5 check_dns
run 6 check_repo
