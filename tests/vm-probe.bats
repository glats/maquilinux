#!/usr/bin/env bats
# Tests for scripts/vm-probe.sh: the R1 QEMU probe harness. Workers cannot run
# QEMU, so every test here drives the parser and planner offline against
# recorded serial logs and a fake qemu + fake timeout on PATH.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$ROOT/scripts/vm-probe.sh"
    EM="$ROOT/scripts/evidence-manifest.sh"
    FIX="$ROOT/tests/fixtures/serial"

    # A fake qemu-system-x86_64 that copies a fixture to the serial path and
    # exits with a configurable status; a fake timeout that drops its own
    # three leading arguments and execs the qemu, passing its status through.
    BIN="$BATS_TEST_TMPDIR/bin"
    mkdir -p "$BIN"
    cat > "$BIN/qemu-system-x86_64" <<'EOF'
#!/usr/bin/env bash
prev=""
serial=""
for a in "$@"; do
    if [ "$prev" = "-serial" ]; then serial="${a#file:}"; break; fi
    prev="$a"
done
if [ -n "$serial" ] && [ -n "${QEMU_FIXTURE:-}" ]; then
    cp "$QEMU_FIXTURE" "$serial"
fi
exit "${QEMU_EXIT:-0}"
EOF
    chmod +x "$BIN/qemu-system-x86_64"
    cat > "$BIN/timeout" <<'EOF'
#!/usr/bin/env bash
shift 3
exec "$@"
EOF
    chmod +x "$BIN/timeout"
    export PATH="$BIN:$PATH"

    # A git repo so the manifest's git_revision resolves without the project
    # worktree. Evidence and manifests land here, never in the repository.
    GITDIR="$BATS_TEST_TMPDIR/repo"
    mkdir -p "$GITDIR"
    git -C "$GITDIR" init >/dev/null 2>&1
    git -C "$GITDIR" config user.email test@example.com
    git -C "$GITDIR" config user.name test
    printf 'x\n' > "$GITDIR/f"
    git -C "$GITDIR" add f
    git -C "$GITDIR" commit -qm init

    ISO="$BATS_TEST_TMPDIR/test.iso"
    printf 'iso content\n' > "$ISO"
    OUT="$BATS_TEST_TMPDIR/evidence"

    export MQL_EVIDENCE_NOW="2026-11-11T19:00:00Z"
}

# ---------------------------------------------------------------------------
# parse: marker protocol over every fixture
# ---------------------------------------------------------------------------

@test "parse: all-pass with clean poweroff is exit 0" {
    run "$SCRIPT" parse "$FIX/all-pass.log" --expect 3
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "probe 1 exit 0" ]
    [ "${lines[1]}" = "probe 2 exit 0" ]
    [ "${lines[2]}" = "probe 3 exit 0" ]
    [ "${lines[3]}" = "shutdown clean" ]
}

@test "parse: CRLF line endings parse identically" {
    run "$SCRIPT" parse "$FIX/all-pass-crlf.log" --expect 3
    [ "$status" -eq 0 ]
    [ "$output" = "$(printf 'probe 1 exit 0\nprobe 2 exit 0\nprobe 3 exit 0\nshutdown clean')" ]
}

@test "parse: the echoed command line is ignored" {
    run "$SCRIPT" parse "$FIX/echoed.log" --expect 2
    [ "$status" -eq 0 ]
    [ "$output" = "$(printf 'probe 1 exit 0\nprobe 2 exit 0\nshutdown clean')" ]
}

@test "parse: a failing probe is a guest failure (exit 1)" {
    run "$SCRIPT" parse "$FIX/failing-probe.log" --expect 3
    [ "$status" -eq 1 ]
    [[ "$output" == *"probe 2 exit 1"* ]]
    [[ "$output" == *"shutdown clean"* ]]
}

@test "parse: a marker without a numeric code is malformed (exit 2)" {
    run "$SCRIPT" parse "$FIX/missing-code.log" --expect 3
    [ "$status" -eq 2 ]
    [[ "$output" == *"probe 1 exit 0"* ]]
}

@test "parse: truncated log with no poweroff is missing shutdown (exit 1)" {
    run "$SCRIPT" parse "$FIX/truncated.log" --expect 3
    [ "$status" -eq 1 ]
    [[ "$output" == *"probe 3 exit 0"* ]]
    [[ "$output" == *"shutdown missing"* ]]
}

@test "parse: missing probes is a guest failure (exit 1)" {
    run "$SCRIPT" parse "$FIX/missing-probes.log" --expect 3
    [ "$status" -eq 1 ]
    [[ "$output" == *"probe 1 exit 0"* ]]
    [[ "$output" == *"probe 2 exit 0"* ]]
    [[ "$output" != *"probe 3 exit"* ]]
}

@test "parse: usage errors exit 2" {
    run "$SCRIPT" parse
    [ "$status" -eq 2 ]

    run "$SCRIPT" parse "$FIX/all-pass.log"
    [ "$status" -eq 2 ]

    run "$SCRIPT" parse "$FIX/all-pass.log" --expect nope
    [ "$status" -eq 2 ]
}

# ---------------------------------------------------------------------------
# plan: the exact qemu command, one argument per line
# ---------------------------------------------------------------------------

@test "plan: the default command is one argument per line" {
    run "$SCRIPT" plan --iso "$ISO" --evidence "$OUT"
    [ "$status" -eq 0 ]
    [ "$output" = "$(printf 'timeout\n--signal=TERM\n--kill-after=5s\n300s\nqemu-system-x86_64\n-no-user-config\n-machine\npc\n-accel\nkvm\n-m\n2G\n-smp\n2\n-cdrom\n%s\n-boot\norder=d\n-display\nnone\n-monitor\nnone\n-serial\nfile:%s/serial.log\n-nic\nnone\n-no-reboot' "$ISO" "$OUT")" ]
}

@test "plan: the architecture row picks the qemu binary" {
    run "$SCRIPT" plan --iso "$ISO" --evidence "$OUT" --arch i686
    [ "$status" -eq 0 ]
    [[ "$output" == *"qemu-system-i386"* ]]
    [[ "$output" != *"qemu-system-x86_64"* ]]
}

@test "plan: an extra aarch64 row gives qemu-system-aarch64" {
    export MQL_ARCH_EXTRA_ROWS='aarch64|aarch64-linux-gnu||aarch64|qemu-system-aarch64|bios uefi'
    run "$SCRIPT" plan --iso "$ISO" --evidence "$OUT" --arch aarch64
    [ "$status" -eq 0 ]
    [[ "$output" == *"qemu-system-aarch64"* ]]
}

@test "plan: MQL_ARCH overrides the default architecture" {
    export MQL_ARCH=i686
    run "$SCRIPT" plan --iso "$ISO" --evidence "$OUT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"qemu-system-i386"* ]]
}

@test "plan: no disks, shares or hostfwd are ever passed" {
    run "$SCRIPT" plan --iso "$ISO" --evidence "$OUT"
    [ "$status" -eq 0 ]
    [[ "$output" != *"-drive"* ]]
    [[ "$output" != *"-virtfs"* ]]
    [[ "$output" != *"hostfwd"* ]]
}

@test "plan: --net user switches the nic, --timeout/memory/cpus are honored" {
    run "$SCRIPT" plan --iso "$ISO" --evidence "$OUT" --net user --timeout 120 --memory 4G --cpus 4
    [ "$status" -eq 0 ]
    [[ "$output" == *"120s"* ]]
    [[ "$output" == *"-m"*"4G"* ]]
    [[ "$output" == *"-smp"*"4"* ]]
    [[ "$output" == *"-nic"*"user"* ]]
}

@test "plan: an unknown architecture is a usage error" {
    run "$SCRIPT" plan --iso "$ISO" --evidence "$OUT" --arch bogus
    [ "$status" -eq 2 ]
}

# ---------------------------------------------------------------------------
# run: executes the plan and records an evidence manifest
# ---------------------------------------------------------------------------

@test "run: a clean boot records a passing manifest" {
    cd "$GITDIR"
    export QEMU_FIXTURE="$FIX/all-pass.log"
    export QEMU_EXIT=0

    run "$SCRIPT" run --iso "$ISO" --evidence "$OUT" --expect 3 --manifest "$OUT/manifest.json"
    [ "$status" -eq 0 ]

    run "$EM" validate "$OUT/manifest.json"
    [ "$status" -eq 0 ]

    grep -q '"result": "pass"' "$OUT/manifest.json"
}

@test "run: a qemu timeout (124) is never success even if probes pass" {
    cd "$GITDIR"
    export QEMU_FIXTURE="$FIX/truncated.log"
    export QEMU_EXIT=124

    run "$SCRIPT" run --iso "$ISO" --evidence "$OUT" --expect 3 --manifest "$OUT/manifest.json"
    [ "$status" -ne 0 ]

    run "$EM" validate "$OUT/manifest.json"
    [ "$status" -eq 0 ]

    grep -q '"result": "fail"' "$OUT/manifest.json"
}

@test "run: a failing probe records a failing manifest" {
    cd "$GITDIR"
    export QEMU_FIXTURE="$FIX/failing-probe.log"
    export QEMU_EXIT=0

    run "$SCRIPT" run --iso "$ISO" --evidence "$OUT" --expect 3 --manifest "$OUT/manifest.json"
    [ "$status" -ne 0 ]

    run "$EM" validate "$OUT/manifest.json"
    [ "$status" -eq 0 ]

    grep -q '"result": "fail"' "$OUT/manifest.json"
}
