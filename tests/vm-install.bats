#!/usr/bin/env bats
# Tests for scripts/vm-install.sh (the R2 install harness) and the probe
# fixtures it ships. Workers cannot run QEMU: a fake qemu-system-x86_64,
# qemu-img, xorriso, openssl and timeout on PATH record their argv and replay
# canned serial output.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$ROOT/scripts/vm-install.sh"
    EM="$ROOT/scripts/evidence-manifest.sh"
    ANS="$ROOT/tests/fixtures/answers"
    PROBES="$ROOT/tests/fixtures/probes"

    BIN="$BATS_TEST_TMPDIR/bin"
    ST="$BATS_TEST_TMPDIR/state"
    mkdir -p "$BIN" "$ST"
    export ST

    cat > "$BIN/qemu-system-x86_64" <<'EOF'
#!/usr/bin/env bash
n=$(cat "$ST/n" 2>/dev/null || echo 0)
n=$((n + 1))
echo "$n" > "$ST/n"
printf '%s\n' "$@" > "$ST/argv-$n"
serial=""
prev=""
for a in "$@"; do
    if [ "$prev" = "-serial" ]; then serial="$a"; fi
    prev="$a"
done
case "$serial" in
    pipe:*)
        base="${serial#pipe:}"
        exec 3>>"$base.out"
        exec 4<>"$base.in"
        printf 'Please enter passphrase for disk maqui-root:' >&3
        IFS= read -r -t 10 line <&4 || line="NO-PASSPHRASE"
        printf '%s\n' "$line" > "$ST/passin-$n"
        [ -f "$ST/serial-$n" ] && cat "$ST/serial-$n" >&3
        ;;
    file:*)
        [ -f "$ST/serial-$n" ] && cp "$ST/serial-$n" "${serial#file:}"
        ;;
esac
exit "$(cat "$ST/exit-$n" 2>/dev/null || echo 0)"
EOF
    cat > "$BIN/timeout" <<'EOF'
#!/usr/bin/env bash
echo "$3" >> "$ST/timeouts"
shift 3
exec "$@"
EOF
    cat > "$BIN/qemu-img" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$ST/qemu-img"
if [ "$1" = create ]; then : > "$4"; fi
EOF
    cat > "$BIN/xorriso" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$ST/xorriso"
case "$*" in
    *-pvd_info*)
        printf "Volume id    : 'MAQUI_LIVE'\nVolume Id    : MAQUI_LIVE\n"
        ;;
    *"-osirrox on"*)
        prev=""
        for a in "$@"; do
            case "$prev" in
                /boot/vmlinuz) echo kernel > "$a" ;;
                /boot/initramfs.img) echo initrd > "$a" ;;
            esac
            prev="$a"
        done
        ;;
    *mkisofs*)
        out="" label="" src=""
        prev=""
        for a in "$@"; do
            [ "$prev" = "-o" ] && out="$a"
            [ "$prev" = "-V" ] && label="$a"
            prev="$a"
            src="$a"
        done
        echo "$label" > "$out"
        rm -rf "$out.d"
        cp -r "$src" "$out.d"
        ;;
esac
EOF
    cat > "$BIN/openssl" <<'EOF'
#!/usr/bin/env bash
case "$1" in
    rand)
        c=$(cat "$ST/rand" 2>/dev/null || echo 0)
        c=$((c + 1))
        echo "$c" > "$ST/rand"
        echo "throwaway-$c"
        ;;
    passwd)
        read -r pw
        echo "\$6\$stub\$hash-of-$pw"
        ;;
esac
EOF
    chmod +x "$BIN"/*
    export PATH="$BIN:$PATH"

    GITDIR="$BATS_TEST_TMPDIR/repo"
    mkdir -p "$GITDIR"
    git -C "$GITDIR" init >/dev/null 2>&1
    git -C "$GITDIR" config user.email test@example.com
    git -C "$GITDIR" config user.name test
    git -C "$GITDIR" config commit.gpgsign false
    printf 'x\n' > "$GITDIR/f"
    git -C "$GITDIR" add f
    git -C "$GITDIR" commit -qm init

    ISO="$BATS_TEST_TMPDIR/live.iso"
    printf 'iso content\n' > "$ISO"
    OUT="$BATS_TEST_TMPDIR/evidence"
    export MQL_EVIDENCE_NOW="2026-11-11T19:00:00Z"

    OVMF_CODE="$BATS_TEST_TMPDIR/OVMF_CODE.fd"
    OVMF_VARS="$BATS_TEST_TMPDIR/OVMF_VARS.fd"
    printf 'code\n' > "$OVMF_CODE"
    printf 'vars\n' > "$OVMF_VARS"
    unset MQL_OVMF_CODE MQL_OVMF_VARS

    printf 'MAQUI_PROBE_1_EXIT:0\nreboot: Power down\n' > "$ST/serial-1"
    boot_log > "$ST/serial-2"
    boot_log > "$ST/serial-3"
}

boot_log() {
    local n
    for n in 1 2 3 4 5 6 7 8; do
        printf 'MAQUI_PROBE_%s_EXIT:0\n' "$n"
    done
    printf 'reboot: Power down\n'
}

run_install() {
    cd "$GITDIR"
    run "$SCRIPT" run --iso "$ISO" --evidence "$OUT" "$@"
}

argv() { cat "$ST/argv-$1"; }

# ---------------------------------------------------------------------------
# usage
# ---------------------------------------------------------------------------

@test "usage: required options and bad values exit 2 before anything runs" {
    cd "$GITDIR"
    run "$SCRIPT" run --evidence "$OUT" --firmware bios --answers "$ANS/bios-ext4-plain"
    [ "$status" -eq 2 ]
    run "$SCRIPT" run --iso "$ISO" --evidence "$OUT" --answers "$ANS/bios-ext4-plain"
    [ "$status" -eq 2 ]
    run "$SCRIPT" run --iso "$ISO" --evidence "$OUT" --firmware bios
    [ "$status" -eq 2 ]
    run "$SCRIPT" run --iso "$ISO" --evidence "$OUT" --firmware coreboot --answers "$ANS/bios-ext4-plain"
    [ "$status" -eq 2 ]
    run "$SCRIPT" run --iso "$ISO" --evidence "$OUT" --firmware bios --answers "$ANS/bios-ext4-plain" --net hostfwd
    [ "$status" -eq 2 ]
    run "$SCRIPT" run --iso "$ISO" --evidence "$OUT" --firmware bios --answers "$ANS/bios-ext4-plain" --boots nope
    [ "$status" -eq 2 ]
    run "$SCRIPT" run --iso "$ISO" --evidence "$OUT" --firmware bios --answers "$ANS/bios-ext4-plain" --disk-size big
    [ "$status" -eq 2 ]
    run "$SCRIPT" run --iso "$ISO" --evidence "$OUT" --firmware bios --answers "$BATS_TEST_TMPDIR/nodir"
    [ "$status" -eq 2 ]
    run "$SCRIPT" bogus
    [ "$status" -eq 2 ]
    [ ! -e "$ST/n" ]
}

@test "usage: an answers dir without a numeric expect file exits 2" {
    cp -r "$ANS/bios-ext4-plain" "$BATS_TEST_TMPDIR/bad"
    echo nope > "$BATS_TEST_TMPDIR/bad/expect"
    run_install --firmware bios --answers "$BATS_TEST_TMPDIR/bad"
    [ "$status" -eq 2 ]
    [ ! -e "$ST/n" ]
}

@test "uefi without OVMF configuration exits 2 and never starts qemu or creates a disk" {
    run_install --firmware uefi --answers "$ANS/uefi-ext4-plain"
    [ "$status" -eq 2 ]
    [ ! -e "$ST/n" ]
    [ ! -e "$ST/qemu-img" ]
}

@test "uefi with only MQL_OVMF_CODE set exits 2" {
    export MQL_OVMF_CODE="$OVMF_CODE"
    run_install --firmware uefi --answers "$ANS/uefi-ext4-plain"
    [ "$status" -eq 2 ]
    [[ "$output" == *"MQL_OVMF_VARS"* ]]
}

# ---------------------------------------------------------------------------
# phases and argv assembly
# ---------------------------------------------------------------------------

@test "bios: one install phase then two disk boots, each a separate qemu run" {
    run_install --firmware bios --answers "$ANS/bios-ext4-plain"
    [ "$status" -eq 0 ]
    [ "$(cat "$ST/n")" = 3 ]
    [ "$(cat "$ST/qemu-img")" = "create -f qcow2 $OUT/disk.qcow2 20G" ]

    run argv 1
    [[ "$output" == *$'-machine\npc\n'* ]]
    [[ "$output" == *$'-kernel\n'"$OUT/vmlinuz"$'\n'* ]]
    [[ "$output" == *$'-initrd\n'"$OUT/initramfs.img"$'\n'* ]]
    [[ "$output" == *$'-append\nroot=live:CDLABEL=MAQUI_LIVE rd.live.image console=tty0 console=ttyS0,115200 maqui.autoinstall\n'* ]]
    [[ "$output" == *$'-drive\nfile='"$ISO"$',media=cdrom,readonly=on\n'* ]]
    [[ "$output" == *$'-drive\nfile='"$OUT"$'/answers.iso,media=cdrom,readonly=on\n'* ]]
    [[ "$output" == *$'-drive\nfile='"$OUT"$'/disk.qcow2,if=virtio\n'* ]]
    [[ "$output" == *$'-serial\nfile:'"$OUT"$'/install/serial.log\n'* ]]
    [[ "$output" == *$'-no-reboot'* ]]

    for n in 2 3; do
        run argv "$n"
        [[ "$output" == *$'-drive\nfile='"$OUT"$'/disk.qcow2,if=virtio\n'* ]]
        [[ "$output" == *$'-boot\norder=c\n'* ]]
        [[ "$output" != *"-kernel"* ]]
        [[ "$output" != *"media=cdrom"* ]]
        [[ "$output" != *"-cdrom"* ]]
    done
    run argv 2
    [[ "$output" == *$'-serial\nfile:'"$OUT"$'/boot-1/serial.log\n'* ]]
    run argv 3
    [[ "$output" == *$'-serial\nfile:'"$OUT"$'/boot-2/serial.log\n'* ]]
}

@test "installer and disk boot phases omit the QA serial because no probe medium is attached" {
    run_install --firmware bios --answers "$ANS/bios-ext4-plain"
    [ "$status" -eq 0 ]
    for n in 1 2 3; do
        run argv "$n"
        [[ "$output" != *"-smbios"* ]]
        [[ "$output" != *"type=1,serial=MAQUI_QA_PROBE"* ]]
    done
}

@test "kernel, initramfs and volume id are extracted from the iso with xorriso" {
    run_install --firmware bios --answers "$ANS/bios-ext4-plain"
    [ "$status" -eq 0 ]
    grep -q -- "-osirrox on -indev $ISO -extract /boot/vmlinuz $OUT/vmlinuz -extract /boot/initramfs.img $OUT/initramfs.img" "$ST/xorriso"
    grep -q -- "-indev $ISO -pvd_info" "$ST/xorriso"
    grep -q -- "-as mkisofs -V MAQUI_ANSWERS" "$ST/xorriso"
    [ "$(cat "$OUT/answers.iso")" = MAQUI_ANSWERS ]
}

@test "uefi: q35 and both pflash drives on every run, vars copied once" {
    export MQL_OVMF_CODE="$OVMF_CODE" MQL_OVMF_VARS="$OVMF_VARS"
    run_install --firmware uefi --answers "$ANS/uefi-ext4-plain"
    [ "$status" -eq 0 ]
    cmp "$OVMF_VARS" "$OUT/OVMF_VARS.fd"
    for n in 1 2 3; do
        run argv "$n"
        [[ "$output" == *$'-machine\nq35\n'* ]]
        [[ "$output" == *$'-drive\nif=pflash,format=raw,readonly=on,file='"$OVMF_CODE"$'\n'* ]]
        [[ "$output" == *$'-drive\nif=pflash,format=raw,file='"$OUT"$'/OVMF_VARS.fd\n'* ]]
    done
}

@test "options: --disk-size, --net, --boots and --timeout are honored" {
    printf 'MAQUI_PROBE_1_EXIT:0\nreboot: Power down\n' > "$ST/serial-1"
    for n in 2 3 4; do boot_log > "$ST/serial-$n"; done
    run_install --firmware bios --answers "$ANS/bios-ext4-plain" --disk-size 8G --net user --boots 3 --timeout 90
    [ "$status" -eq 0 ]
    [ "$(cat "$ST/n")" = 4 ]
    grep -q ' 8G$' "$ST/qemu-img"
    run argv 4
    [[ "$output" == *$'-nic\nuser\n'* ]]
    [ "$(sort -u "$ST/timeouts")" = 90s ]
}

@test "the default phase timeout is 600 s" {
    run_install --firmware bios --answers "$ANS/bios-ext4-plain"
    [ "$status" -eq 0 ]
    [ "$(sort -u "$ST/timeouts")" = 600s ]
}

@test "--skip-install runs only disk boots on the existing disk" {
    run_install --firmware bios --answers "$ANS/bios-ext4-plain"
    [ "$status" -eq 0 ]
    rm -f "$ST/n" "$ST/qemu-img" "$ST/xorriso"
    cp "$ST/serial-2" "$ST/serial-1"

    run_install --firmware bios --answers "$ANS/bios-ext4-plain" --skip-install --boots 1
    [ "$status" -eq 0 ]
    [ "$(cat "$ST/n")" = 1 ]
    [ ! -e "$ST/qemu-img" ]
    [ ! -e "$ST/xorriso" ]
    run argv 1
    [[ "$output" == *$'-boot\norder=c\n'* ]]
    [[ "$output" != *"-kernel"* ]]
}

@test "--skip-install without an existing disk exits 2" {
    run_install --firmware bios --answers "$ANS/bios-ext4-plain" --skip-install
    [ "$status" -eq 2 ]
    [ ! -e "$ST/n" ]
}

@test "--skip-install keeps the uefi variable store of the install" {
    export MQL_OVMF_CODE="$OVMF_CODE" MQL_OVMF_VARS="$OVMF_VARS"
    run_install --firmware uefi --answers "$ANS/uefi-ext4-plain"
    [ "$status" -eq 0 ]
    printf 'nvram written by the guest\n' > "$OUT/OVMF_VARS.fd"
    cp "$ST/serial-2" "$ST/serial-1"
    run_install --firmware uefi --answers "$ANS/uefi-ext4-plain" --skip-install --boots 1
    [ "$status" -eq 0 ]
    [ "$(cat "$OUT/OVMF_VARS.fd")" = "nvram written by the guest" ]
}

# ---------------------------------------------------------------------------
# failures
# ---------------------------------------------------------------------------

@test "install phase timeout (124) fails, skips the boots and records a failing manifest" {
    echo 124 > "$ST/exit-1"
    run_install --firmware bios --answers "$ANS/bios-ext4-plain" --manifest "$OUT/manifest.json"
    [ "$status" -ne 0 ]
    [ "$(cat "$ST/n")" = 1 ]
    run "$EM" validate "$OUT/manifest.json"
    [ "$status" -eq 0 ]
    grep -q '"result": "fail"' "$OUT/manifest.json"
}

@test "a boot timeout (124) is never success even if the probes passed" {
    echo 124 > "$ST/exit-3"
    run_install --firmware bios --answers "$ANS/bios-ext4-plain" --manifest "$OUT/manifest.json"
    [ "$status" -ne 0 ]
    run "$EM" validate "$OUT/manifest.json"
    [ "$status" -eq 0 ]
    grep -q '"result": "fail"' "$OUT/manifest.json"
}

@test "a failing installed-system probe fails the run" {
    boot_log | sed 's/MAQUI_PROBE_6_EXIT:0/MAQUI_PROBE_6_EXIT:1/' > "$ST/serial-2"
    run_install --firmware bios --answers "$ANS/bios-ext4-plain" --manifest "$OUT/manifest.json"
    [ "$status" -eq 1 ]
    grep -q '"result": "fail"' "$OUT/manifest.json"
}

@test "fewer probe markers than the expect file declares fails the run" {
    printf 'MAQUI_PROBE_1_EXIT:0\nMAQUI_PROBE_2_EXIT:0\nreboot: Power down\n' > "$ST/serial-2"
    run_install --firmware bios --answers "$ANS/bios-ext4-plain" --manifest "$OUT/manifest.json"
    [ "$status" -eq 1 ]
}

@test "a boot without a clean poweroff fails the run" {
    boot_log | grep -v 'Power down' > "$ST/serial-3"
    run_install --firmware bios --answers "$ANS/bios-ext4-plain" --manifest "$OUT/manifest.json"
    [ "$status" -eq 1 ]
}

@test "the install phase needs its marker" {
    printf 'reboot: Power down\n' > "$ST/serial-1"
    run_install --firmware bios --answers "$ANS/bios-ext4-plain" --manifest "$OUT/manifest.json"
    [ "$status" -eq 1 ]
    [ "$(cat "$ST/n")" = 1 ]
}

# ---------------------------------------------------------------------------
# answers: placeholders, probe bundle, luks
# ---------------------------------------------------------------------------

@test "placeholders are replaced in the evidence copy only, with distinct hashes" {
    run_install --firmware bios --answers "$ANS/bios-btrfs-plain"
    [ "$status" -eq 0 ]
    conf="$OUT/answers/install.conf"
    ! grep -q '@@' "$conf"
    root_hash="$(sed -n 's/^ROOT_PASSWORD_HASH=//p' "$conf")"
    user_hash="$(sed -n 's/^USER_PASSWORD_HASH=//p' "$conf")"
    [[ "$root_hash" == '$6$'* ]]
    [[ "$user_hash" == '$6$'* ]]
    [ "$root_hash" != "$user_hash" ]
    grep -q '@@ROOT_HASH@@' "$ANS/bios-btrfs-plain/install.conf"
    ! grep -q '@@' "$OUT/answers.iso.d/install.conf"
}

@test "the installed probe is bundled with the expected values of install.conf" {
    run_install --firmware bios --answers "$ANS/bios-btrfs-plain"
    [ "$status" -eq 0 ]
    probe="$OUT/answers/probe.sh"
    [ "$(head -n 1 "$probe")" = "#!/bin/sh" ]
    grep -qx 'FS=btrfs' "$probe"
    grep -qx 'HOSTNAME=maqui-bios-btrfs-plain' "$probe"
    grep -qx 'USER_NAME=maqui' "$probe"
    grep -qx 'ZRAM=yes' "$probe"
    grep -qx 'ENCRYPT=no' "$probe"
    grep -qx 'BOOTS=2' "$probe"
    grep -q 'MAQUI_PROBE_%s_EXIT' "$probe"
    cmp "$OUT/answers/expect.env" <(grep -E '^(FS|HOSTNAME|USER_NAME|ZRAM|ENCRYPT|BOOTS)=' "$probe")
    [ -x "$OUT/answers/probe.sh" ]
    sh -n "$probe"
}

@test "an answers dir that brings its own probe.sh keeps it" {
    cp -r "$ANS/bios-ext4-plain" "$BATS_TEST_TMPDIR/own"
    printf '#!/bin/sh\necho custom\n' > "$BATS_TEST_TMPDIR/own/probe.sh"
    run_install --firmware bios --answers "$BATS_TEST_TMPDIR/own"
    [ "$status" -eq 0 ]
    cmp "$BATS_TEST_TMPDIR/own/probe.sh" "$OUT/answers/probe.sh"
}

@test "plain installs use file serial, no luks.pass and no pipes" {
    run_install --firmware bios --answers "$ANS/bios-ext4-plain"
    [ "$status" -eq 0 ]
    [ ! -e "$OUT/answers/luks.pass" ]
    [ ! -p "$OUT/boot-1/serial.in" ]
}

@test "luks: a throwaway passphrase is generated into the evidence copy only" {
    run_install --firmware bios --answers "$ANS/bios-ext4-luks"
    [ "$status" -eq 0 ]
    [ -s "$OUT/answers/luks.pass" ]
    [ ! -e "$ANS/bios-ext4-luks/luks.pass" ]
    [ "$(stat -c %a "$OUT/answers/luks.pass")" = 600 ]
    [ "$(tr -d '\n' < "$OUT/answers/luks.pass" | wc -c)" -eq "$(wc -c < "$OUT/answers/luks.pass")" ]
    [ -f "$OUT/answers.iso.d/luks.pass" ]
}

@test "luks: disk boots use a serial pipe and the reader types the passphrase" {
    run_install --firmware bios --answers "$ANS/bios-ext4-luks"
    [ "$status" -eq 0 ]
    run argv 1
    [[ "$output" == *$'-serial\nfile:'"$OUT"$'/install/serial.log\n'* ]]
    for n in 2 3; do
        run argv "$n"
        b=$((n - 1))
        [[ "$output" == *$'-serial\npipe:'"$OUT/boot-$b"$'/serial\n'* ]]
        [ "$(cat "$ST/passin-$n")" = "$(cat "$OUT/answers/luks.pass")" ]
        grep -q 'passphrase' "$OUT/boot-$b/serial.log"
        grep -q 'MAQUI_PROBE_8_EXIT:0' "$OUT/boot-$b/serial.log"
        grep -q 'reboot: Power down' "$OUT/boot-$b/serial.log"
    done
}

@test "luks: a luks.pass supplied with the answers is used, not regenerated" {
    cp -r "$ANS/bios-ext4-luks" "$BATS_TEST_TMPDIR/lk"
    printf 'supplied-throwaway' > "$BATS_TEST_TMPDIR/lk/luks.pass"
    run_install --firmware bios --answers "$BATS_TEST_TMPDIR/lk"
    [ "$status" -eq 0 ]
    [ "$(cat "$OUT/answers/luks.pass")" = supplied-throwaway ]
    [ "$(cat "$ST/passin-2")" = supplied-throwaway ]
}

@test "luks: --skip-install reuses the passphrase the disk was encrypted with" {
    run_install --firmware bios --answers "$ANS/bios-ext4-luks"
    [ "$status" -eq 0 ]
    pass="$(cat "$OUT/answers/luks.pass")"
    rm -f "$ST/n" "$ST/passin-"*
    cp "$ST/serial-2" "$ST/serial-1"
    run_install --firmware bios --answers "$ANS/bios-ext4-luks" --skip-install --boots 1
    [ "$status" -eq 0 ]
    [ "$(cat "$ST/passin-1")" = "$pass" ]
}

@test "luks: the serial reader does not outlive the run" {
    command -v pgrep >/dev/null || skip "pgrep not available"
    run_install --firmware bios --answers "$ANS/bios-ext4-luks"
    [ "$status" -eq 0 ]
    ! pgrep -f "$OUT/boot-1/serial.out" >/dev/null
}

# ---------------------------------------------------------------------------
# manifest
# ---------------------------------------------------------------------------

@test "--max-boots bakes a larger boot allowance than the boots the run performs" {
    run_install --firmware bios --answers "$ANS/bios-ext4-plain" --boots 1 --max-boots 3
    [ "$status" -eq 0 ]
    grep -qx 'BOOTS=3' "$OUT/answers/expect.env"
    grep -qx 'BOOTS=3' "$OUT/answers/probe.sh"
    [ "$(grep -c '^boot-' <<<"$(ls "$OUT")")" -eq 1 ]
}

@test "manifest: --odd-task labels dev-lane evidence" {
    run_install --firmware bios --answers "$ANS/bios-ext4-plain" --manifest "$OUT/manifest.json" --odd-task master-plan/R2.6-dev
    [ "$status" -eq 0 ]
    grep -q '"odd_task": "master-plan/R2.6-dev"' "$OUT/manifest.json"
}

@test "manifest: stage R2, role qualifier, odd-task master-plan/R2.6, validates" {
    run_install --firmware bios --answers "$ANS/bios-ext4-plain" --manifest "$OUT/manifest.json"
    [ "$status" -eq 0 ]
    run "$EM" validate "$OUT/manifest.json"
    [ "$status" -eq 0 ]
    grep -q '"stage": "R2"' "$OUT/manifest.json"
    grep -q '"role": "qualifier"' "$OUT/manifest.json"
    grep -q '"odd_task": "master-plan/R2.6"' "$OUT/manifest.json"
    grep -q '"result": "pass"' "$OUT/manifest.json"
    for id in install-qemu-exit install-probe-1 install-shutdown \
        boot-1-qemu-exit boot-1-probe-8 boot-1-shutdown boot-2-probe-1 boot-2-shutdown; do
        grep -q "\"id\": \"$id\"" "$OUT/manifest.json"
    done
    grep -q 'serial.log' "$OUT/manifest.json"
    ! grep -q 'luks.pass' "$OUT/manifest.json"
}

@test "manifest: defaults to evidence/manifest.json" {
    run_install --firmware bios --answers "$ANS/bios-ext4-plain"
    [ "$status" -eq 0 ]
    run "$EM" validate "$OUT/manifest.json"
    [ "$status" -eq 0 ]
}

# ---------------------------------------------------------------------------
# fixtures: the answer templates
# ---------------------------------------------------------------------------

@test "answers: eight templates, each with install.conf and expect, none with secrets" {
    [ "$(ls "$ANS" | wc -l)" -eq 8 ]
    for t in bios uefi; do for f in ext4 btrfs; do for e in plain luks; do
        d="$ANS/$t-$f-$e"
        [ -f "$d/install.conf" ]
        [ "$(cat "$d/expect")" = 8 ]
        [ ! -e "$d/luks.pass" ]
        grep -qx "FIRMWARE=$t" "$d/install.conf"
        grep -qx "FS=$f" "$d/install.conf"
        grep -qx 'SERIAL_CONSOLE=yes' "$d/install.conf"
        grep -qx 'POWEROFF=yes' "$d/install.conf"
        grep -qx 'YES_WIPE=/dev/vda' "$d/install.conf"
        grep -qx 'DISK=/dev/vda' "$d/install.conf"
        grep -qx 'ROOT_PASSWORD_HASH=@@ROOT_HASH@@' "$d/install.conf"
        grep -qx 'USER_PASSWORD_HASH=@@USER_HASH@@' "$d/install.conf"
        grep -qx 'PROBE_SCRIPT=/run/maqui-answers/probe.sh' "$d/install.conf"
        if [ "$e" = luks ]; then
            grep -qx 'ENCRYPT=yes' "$d/install.conf"
            grep -qx 'LUKS_PASSPHRASE_FILE=/run/maqui-answers/luks.pass' "$d/install.conf"
        else
            grep -qx 'ENCRYPT=no' "$d/install.conf"
        fi
        ! grep -q '\$6\$' "$d/install.conf"
    done; done; done
}

# ---------------------------------------------------------------------------
# fixtures: probes, run against fake commands
# ---------------------------------------------------------------------------

fake_cmd() {
    local name="$1"
    shift
    printf '#!/bin/sh\n%s\n' "$*" > "$PBIN/$name"
    chmod +x "$PBIN/$name"
}

setup_probe_env() {
    PBIN="$BATS_TEST_TMPDIR/pbin"
    mkdir -p "$PBIN"
    PROBE_DIR="$BATS_TEST_TMPDIR/probe"
    mkdir -p "$PROBE_DIR"
    export MAQUI_PROBE_STATE="$BATS_TEST_TMPDIR/state-var"
    PATH="$PBIN:$PATH"
}

@test "installed-r2 probe: eight passing markers, boot count and poweroff" {
    setup_probe_env
    cp "$PROBES/installed-r2.sh" "$PROBE_DIR/probe.sh"
    printf 'FS=btrfs\nHOSTNAME=qa\nUSER_NAME=maqui\nZRAM=yes\nENCRYPT=yes\nBOOTS=2\n' > "$PROBE_DIR/expect.env"
    fake_cmd findmnt '[ "$1" = --verify ] && exit 0; echo btrfs'
    fake_cmd hostname 'echo qa'
    fake_cmd id 'case "$1" in -nG) echo "maqui wheel";; *) echo uid=1000;; esac'
    fake_cmd swapon 'echo /dev/zram0'
    fake_cmd dnf5 'echo dnf5 5.2'
    fake_cmd poweroff 'echo POWEROFF >> "$ST/poweroff"'
    mkdir -p "$BATS_TEST_TMPDIR/dev"

    export MAQUI_PROBE_MAPPER="$BATS_TEST_TMPDIR/dev/maqui-root"
    : > "$MAQUI_PROBE_MAPPER"

    run sh "$PROBE_DIR/probe.sh"
    [ "$status" -eq 0 ]
    for n in 1 2 3 4 5 6 7 8; do
        [[ "$output" == *"MAQUI_PROBE_${n}_EXIT:0"* ]]
    done
    [ "$(cat "$MAQUI_PROBE_STATE/boot-count")" = 1 ]
    [ -f "$ST/poweroff" ]

    run sh "$PROBE_DIR/probe.sh"
    [[ "$output" == *"MAQUI_PROBE_8_EXIT:0"* ]]
    [ "$(cat "$MAQUI_PROBE_STATE/boot-count")" = 2 ]

    run sh "$PROBE_DIR/probe.sh"
    [[ "$output" == *"MAQUI_PROBE_8_EXIT:1"* ]]
}

@test "installed-r2 probe: each mismatch fails its own marker" {
    setup_probe_env
    cp "$PROBES/installed-r2.sh" "$PROBE_DIR/probe.sh"
    printf 'FS=ext4\nHOSTNAME=qa\nUSER_NAME=maqui\nZRAM=yes\nENCRYPT=yes\nBOOTS=2\n' > "$PROBE_DIR/expect.env"
    fake_cmd findmnt '[ "$1" = --verify ] && exit 1; echo btrfs'
    fake_cmd hostname 'echo other'
    fake_cmd id 'case "$1" in -nG) echo "maqui audio";; *) exit 0;; esac'
    fake_cmd swapon 'echo /dev/sda2'
    fake_cmd dnf5 'exit 127'
    fake_cmd poweroff ':'
    export MAQUI_PROBE_MAPPER="$BATS_TEST_TMPDIR/dev/absent"

    run sh "$PROBE_DIR/probe.sh"
    [ "$status" -eq 0 ]
    for n in 1 2 3 4 5 6 7; do
        [[ "$output" == *"MAQUI_PROBE_${n}_EXIT:1"* ]]
    done
    [[ "$output" == *"MAQUI_PROBE_8_EXIT:0"* ]]
}

@test "installed-r2 probe: zram and luks probes pass when not expected" {
    setup_probe_env
    cp "$PROBES/installed-r2.sh" "$PROBE_DIR/probe.sh"
    printf 'FS=ext4\nHOSTNAME=qa\nUSER_NAME=maqui\nZRAM=no\nENCRYPT=no\nBOOTS=2\n' > "$PROBE_DIR/expect.env"
    fake_cmd findmnt 'echo ext4'
    fake_cmd hostname 'echo qa'
    fake_cmd id 'case "$1" in -nG) echo "maqui wheel";; *) exit 0;; esac'
    fake_cmd swapon ':'
    fake_cmd dnf5 ':'
    fake_cmd poweroff ':'
    export MAQUI_PROBE_MAPPER="$BATS_TEST_TMPDIR/dev/absent"

    run sh "$PROBE_DIR/probe.sh"
    [[ "$output" == *"MAQUI_PROBE_5_EXIT:0"* ]]
    [[ "$output" == *"MAQUI_PROBE_6_EXIT:0"* ]]
}

@test "live-r1 probe: six passing markers" {
    setup_probe_env
    fake_cmd id 'echo 0'
    fake_cmd uname 'echo 6.18.0'
    fake_cmd rc-status 'echo " dhcpcd                                [  started  ]"'
    fake_cmd ip 'echo "default via 10.0.2.2 dev eth0"'
    fake_cmd getent 'echo "203.0.113.7 repo.maquilinux.org"'
    fake_cmd curl 'echo "$*" > "$ST/curl"; echo "<repomd><data type=\"primary\"/></repomd>"'
    fake_cmd sleep ':'

    run sh "$PROBES/live-r1.sh"
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" -eq 6 ]
    for n in 1 2 3 4 5 6; do
        [ "${lines[$((n - 1))]}" = "MAQUI_PROBE_${n}_EXIT:0" ]
    done
    grep -q 'https://repo.maquilinux.org/linux/maquilinux/26.4/x86_64/stable/repodata/repomd.xml' "$ST/curl"
    grep -q -- '-fsS' "$ST/curl"
}

@test "live-r1 probe: every failing check fails its own marker" {
    setup_probe_env
    fake_cmd id 'echo 1000'
    fake_cmd uname ':'
    fake_cmd rc-status 'echo " dhcpcd                                [  stopped  ]"'
    fake_cmd ip ':'
    fake_cmd getent 'exit 2'
    fake_cmd curl 'exit 6'
    fake_cmd sleep ':'

    run sh "$PROBES/live-r1.sh"
    [ "${#lines[@]}" -eq 6 ]
    for n in 1 2 3 4 5 6; do
        [[ "${lines[$((n - 1))]}" == "MAQUI_PROBE_${n}_EXIT:"[1-9]* ]]
    done
}

@test "live-r1 probe: the default route may appear late but within 30 seconds" {
    setup_probe_env
    fake_cmd id 'echo 0'
    fake_cmd uname 'echo 6.18.0'
    fake_cmd rc-status 'echo "dhcpcd [ started ]"'
    fake_cmd getent ':'
    fake_cmd curl ':'
    fake_cmd sleep 'echo tick >> "$ST/ticks"'
    fake_cmd ip 'n=$(wc -l 2>/dev/null < "$ST/ticks" || echo 0); [ "$n" -ge 5 ] && echo "default via 10.0.2.2"'

    run sh "$PROBES/live-r1.sh"
    [ "${lines[3]}" = "MAQUI_PROBE_4_EXIT:0" ]
    [ "$(wc -l < "$ST/ticks")" -eq 5 ]
}
