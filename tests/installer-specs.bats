#!/usr/bin/env bats
# Tests for the installer package set: the specs and OpenRC sources that the
# installable image needs (R2.1). Text checks on the spec and source files,
# plus an rpmspec parse where rpmspec exists. Nothing is built.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    PACKAGES="$ROOT/packages"
    SPEC_NAMES="argon2 cryptsetup lzo btrfs-progs dosfstools efivar efibootmgr sudo openssh chrony maqui-zram maqui-installer"
}

spec_of() { echo "$PACKAGES/$1/$1.spec"; }

@test "every installer package spec exists" {
    for n in $SPEC_NAMES; do
        [ -f "$(spec_of "$n")" ] || { echo "missing packages/$n/$n.spec"; return 1; }
    done
}

@test "every installer package spec names itself and uses correct Release" {
    for n in $SPEC_NAMES; do
        grep -qE "^Name:[[:space:]]+$n\$" "$(spec_of "$n")" || { echo "$n: wrong Name"; return 1; }
        case "$n" in
            sudo)
                grep -qE '^Release:[[:space:]]+2\.m264%\{\?dist\}$' "$(spec_of "$n")" || { echo "$n: Release is not 2.m264"; return 1; }
                ;;
            openssh)
                grep -qE '^Release:[[:space:]]+4\.m264%\{\?dist\}$' "$(spec_of "$n")" || { echo "$n: Release is not 4.m264"; return 1; }
                ;;
            chrony)
                grep -qE '^Release:[[:space:]]+3\.m264%\{\?dist\}$' "$(spec_of "$n")" || { echo "$n: Release is not 3.m264"; return 1; }
                ;;
            *)
                grep -qE '^Release:[[:space:]]+1\.m264%\{\?dist\}$' "$(spec_of "$n")" || { echo "$n: Release is not 1.m264"; return 1; }
                ;;
        esac
    done
}

@test "every installer package spec disables debug packages and has a changelog" {
    for n in $SPEC_NAMES; do
        grep -qE '^%(define|global)[[:space:]]+debug_package[[:space:]]+%\{nil\}' "$(spec_of "$n")" || { echo "$n: debug_package"; return 1; }
        grep -q '^%changelog' "$(spec_of "$n")" || { echo "$n: changelog"; return 1; }
    done
}

@test "every installer package spec parses with rpmspec -P" {
    command -v rpmspec >/dev/null || skip "rpmspec not installed"
    for n in $SPEC_NAMES; do
        rpmspec -P "$(spec_of "$n")" >/dev/null 2>&1 || { echo "$n: rpmspec -P failed"; return 1; }
    done
}

@test "no installer package spec calls rc-update or rc-service" {
    for n in $SPEC_NAMES; do
        if grep -vE '^[[:space:]]*#' "$(spec_of "$n")" | grep -qE 'rc-(update|service)'; then
            echo "$n: raw rc-update/rc-service"
            return 1
        fi
    done
}

@test "every local Source of an installer package spec exists in package sources" {
    for n in $SPEC_NAMES; do
        for f in $(sed -nE 's/^Source[0-9]*:[[:space:]]+([^:/[:space:]]+)$/\1/p' "$(spec_of "$n")"); do
            [ -f "$PACKAGES/$n/sources/$f" ] || { echo "$n: packages/$n/sources/$f missing"; return 1; }
        done
    done
}

@test "upstream Source URLs are https" {
    for n in $SPEC_NAMES; do
        for u in $(sed -nE 's/^Source[0-9]*:[[:space:]]+((http|ftp)[^[:space:]]*)$/\1/p' "$(spec_of "$n")"); do
            case "$u" in https://*) ;; *) echo "$n: non-https source $u"; return 1 ;; esac
        done
    done
}

@test "maqui-installer is noarch and carries the installer runtime Requires" {
    s=$(spec_of maqui-installer)
    grep -qE '^BuildArch:[[:space:]]+noarch' "$s"
    req=$(sed -nE 's/^Requires:[[:space:]]+(.*)$/\1/p' "$s" | tr '\n' ' ')
    for r in bash util-linux e2fsprogs dosfstools btrfs-progs cryptsetup grub efibootmgr dracut squashfs-tools kbd tzdata shadow openssl; do
        case " $req " in *" $r "*) ;; *) echo "missing Requires: $r"; return 1 ;; esac
    done
}

@test "maqui-installer installs maqui-install and maqui-autorun from package sources" {
    s=$(spec_of maqui-installer)
    grep -qE '^Source[0-9]*:[[:space:]]+maqui-install$' "$s"
    grep -qE '^Source[0-9]*:[[:space:]]+maqui-autorun\.initd$' "$s"
    grep -qE '/usr/sbin/maqui-install' "$s"
    grep -qE '/etc/init\.d/maqui-autorun' "$s"
}

@test "maqui-installer does not enable maqui-autorun itself" {
    ! grep -qE '^%maqui_service_enable' "$(spec_of maqui-installer)"
}

@test "sudo ships /etc/sudoers.d/10-wheel mode 0440 with the wheel rule" {
    s=$(spec_of sudo)
    grep -qE '^Source[0-9]*:[[:space:]]+sudoers-10-wheel$' "$s"
    grep -qE '^%config\(noreplace\)[[:space:]]+%attr\(0440,[[:space:]]*root,[[:space:]]*root\)[[:space:]]+/etc/sudoers\.d/10-wheel$' "$s"
    grep -qE -- '--with-pam' "$s"
    [ "$(cat "$PACKAGES/sudo/sources/sudoers-10-wheel")" = '%wheel ALL=(ALL:ALL) ALL' ]
}

@test "openssh builds with PAM and generates host keys in start_pre" {
    s=$(spec_of openssh)
    grep -qE -- '--with-pam' "$s"
    grep -qE '^Source[0-9]*:[[:space:]]+sshd\.initd$' "$s"
    awk '/^start_pre\(\)/,/^}/' "$PACKAGES/openssh/sources/sshd.initd" | grep -q 'ssh-keygen -A'
}

@test "cryptsetup disables asciidoc and the ssh token" {
    s=$(spec_of cryptsetup)
    grep -qE -- '--disable-asciidoc' "$s"
    grep -qE -- '--disable-ssh-token' "$s"
}

@test "btrfs-progs disables documentation and python" {
    s=$(spec_of btrfs-progs)
    grep -qE -- '--disable-documentation' "$s"
    grep -qE -- '--disable-python' "$s"
}

@test "chrony ships the chronyd init script and the default pool" {
    s=$(spec_of chrony)
    grep -qE '^Source[0-9]*:[[:space:]]+chronyd\.initd$' "$s"
    grep -q 'pool pool.ntp.org iburst' "$s"
}

@test "chrony ships sysusers.d so the chrony user and group are provided" {
    s=$(spec_of chrony)
    grep -qE '^Source[0-9]*:[[:space:]]+chrony\.sysusers$' "$s"
    grep -q '^%{_sysusersdir}/chrony\.conf$' "$s"
    grep -qE '^u[[:space:]]+chrony[[:space:]]' "$PACKAGES/chrony/sources/chrony.sysusers"
}

@test "maqui-zram is noarch and ships its init script and config" {
    s=$(spec_of maqui-zram)
    grep -qE '^BuildArch:[[:space:]]+noarch' "$s"
    grep -qE '^Source[0-9]*:[[:space:]]+maqui-zram\.initd$' "$s"
    grep -qE '^Source[0-9]*:[[:space:]]+maqui-zram\.confd$' "$s"
}

@test "the installer enables sshd, chronyd and maqui-zram, so their specs never do" {
    for n in openssh chrony maqui-zram; do
        ! grep -qE '^%maqui_service_enable' "$(spec_of "$n")" || { echo "$n: enables its service"; return 1; }
    done
}

@test "the zram init script creates, formats and activates a zstd device, and tears it down" {
    f="$PACKAGES/maqui-zram/sources/maqui-zram.initd"
    grep -q 'modprobe zram' "$f"
    grep -q 'zramctl --find --size "\$size" --algorithm zstd' "$f"
    grep -q 'mkswap' "$f"
    grep -q 'swapon -p 100' "$f"
    grep -q 'swapoff' "$f"
    grep -q 'zramctl --reset' "$f"
    grep -q 'MemTotal' "$f"
    grep -q 'ZRAM_PERCENT' "$f"
}

@test "the zram conf.d sets ZRAM_PERCENT=50" {
    grep -qx 'ZRAM_PERCENT=50' "$PACKAGES/maqui-zram/sources/maqui-zram.confd"
}

@test "the zram size is MemTotal times ZRAM_PERCENT" {
    f="$PACKAGES/maqui-zram/sources/maqui-zram.initd"
    grep -qE 'MemTotal' "$f"
    run grep -E 'size=.*ZRAM_PERCENT' "$f"
    [ "$status" -eq 0 ]
}

@test "every new OpenRC script is openrc-run and declares depend()" {
    for f in openssh/sources/sshd.initd chrony/sources/chronyd.initd maqui-zram/sources/maqui-zram.initd; do
        head -1 "$PACKAGES/$f" | grep -qx '#!/usr/sbin/openrc-run' || { echo "$f: shebang"; return 1; }
        grep -qE '^depend\(\)' "$PACKAGES/$f" || { echo "$f: no depend()"; return 1; }
    done
}

@test "the chronyd init script runs chronyd as its command" {
    grep -q 'command=.*chronyd' "$PACKAGES/chrony/sources/chronyd.initd"
}
