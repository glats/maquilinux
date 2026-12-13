#!/usr/bin/env bats

setup() {
    local root="$BATS_TEST_DIRNAME/.."
    export MQL_PROJECT_ROOT="$BATS_TEST_TMPDIR/project"
    export MQL_ROOTFS="$BATS_TEST_TMPDIR/rootfs"
    export MQL_ARCH_EXTRA_ROWS='aarch64|aarch64-linux-gnu||fork-aarch64|qemu-system-aarch64|bios uefi'
    export CREATEREPO_LOG="$BATS_TEST_TMPDIR/createrepo.log"
    mkdir -p "$MQL_PROJECT_ROOT"/{RPMS/{x86_64,i686,fork-aarch64,noarch},images/comps,bin}
    ln -s "$(realpath "$root/lib")" "$MQL_PROJECT_ROOT/lib"
    touch "$MQL_PROJECT_ROOT/images/comps/comps.xml"
    cat > "$MQL_PROJECT_ROOT/bin/createrepo_c" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" >> "$CREATEREPO_LOG"
EOF
    chmod +x "$MQL_PROJECT_ROOT/bin/createrepo_c"
    export PATH="$MQL_PROJECT_ROOT/bin:$PATH"
    source "$root/lib/repo.sh"
    source "$root/lib/chroot.sh"
}

@test "all and both index noarch with the same comps file as architecture repositories" {
    local mode dir
    for mode in all both; do
        : > "$CREATEREPO_LOG"
        run mql_repo_update "$mode"
        [ "$status" -eq 0 ]
        for dir in x86_64 i686 fork-aarch64 noarch; do
            grep -Fxq "$MQL_PROJECT_ROOT/RPMS/$dir" "$CREATEREPO_LOG"
        done
        [ "$(grep -Fxc -- "--groupfile=$MQL_PROJECT_ROOT/images/comps/comps.xml" "$CREATEREPO_LOG")" -eq 4 ]
    done
}

@test "a single architecture update does not touch noarch" {
    run mql_repo_update aarch64
    [ "$status" -eq 0 ]
    grep -Fxq "$MQL_PROJECT_ROOT/RPMS/fork-aarch64" "$CREATEREPO_LOG"
    ! grep -Fxq "$MQL_PROJECT_ROOT/RPMS/noarch" "$CREATEREPO_LOG"
}

@test "chroot mount writes a separate local repository per directory" {
    find_sudo() { echo sudo_stub; }
    sudo_stub() { "$@"; }
    mountpoint() { return 0; }
    mount() { return 99; }
    run mql_chroot_mount
    [ "$status" -eq 0 ]
    local conf="$MQL_ROOTFS/merged/etc/yum.repos.d/maquilinux-local.repo" dir
    [ "$(grep -c '^\[' "$conf")" -eq 4 ]
    for dir in x86_64 i686 fork-aarch64 noarch; do
        awk -v repo="$dir" '
            $0 == "[maquilinux-local-" repo "]" { active = 1; next }
            /^\[/ { active = 0 }
            active && $0 == "baseurl=file:///mnt/repo/" repo { url = 1 }
            active && $0 == "enabled=1" { enabled = 1 }
            active && $0 == "gpgcheck=0" { gpg = 1 }
            active && $0 == "skip_if_unavailable=1" { skip = 1 }
            active && $0 == "priority=1" { priority = 1 }
            END { exit !(url && enabled && gpg && skip && priority) }
        ' "$conf"
    done
}
