# vm-probe.sh

The R1 QEMU probe harness. It boots a built ISO under QEMU, parses the
guest's serial marker protocol, and records an evidence manifest that a later
promotion step can verify against the exact bytes that were tested.

## Who runs it

Only the **qualifier** role runs this harness, on a trusted host that can
actually run QEMU with KVM. Workers and CI cannot run QEMU: everything below
`run` is exercised offline against recorded serial logs and a fake `qemu` and
`timeout` on `PATH` (see `tests/vm-probe.bats`). The real boot happens later on
the trusted qualifier host.

## Usage

```
vm-probe.sh parse LOG [--expect N]
vm-probe.sh plan --iso ISO --evidence DIR [--arch A] [--timeout S]
    [--memory M] [--cpus C] [--net none|user] [--firmware bios|uefi]
    [--probe-media FILE]
vm-probe.sh run --iso ISO --evidence DIR --expect N --manifest FILE
    [--arch A] [--timeout S] [--memory M] [--cpus C] [--net none|user]
    [--firmware bios|uefi] [--probe-media FILE] [--stage S] [--odd-task T]
```

Exit codes: `0` success, `1` guest failure, `2` usage or malformed input.

`--arch` selects the emulator from the architecture table in `lib/arch.sh`:
the default is the first entry of `arch_list`, `MQL_ARCH` overrides it, and an
explicit `--arch` wins over both. Defaults for the other knobs are `--timeout
300`, `--memory 2G`, `--cpus 2`, `--net none`, `--firmware bios`.

### Firmware

`--firmware bios` (the default) is `-machine pc`. `--firmware uefi` is
`-machine q35` plus two pflash drives right after `-smp`:

```
-drive if=pflash,format=raw,readonly=on,file=$MQL_OVMF_CODE
-drive if=pflash,format=raw,file=<evidence>/OVMF_VARS.fd
```

`MQL_OVMF_CODE` and `MQL_OVMF_VARS` are runner-local settings (the OVMF code
image and the empty variable store of the qualifier host). When either is
unset or unreadable, `plan` and `run` exit `2` and never start qemu. `run`
copies `MQL_OVMF_VARS` to `<evidence>/OVMF_VARS.fd` so the guest has its own
writable variable store; the original is never touched.

### Probe media

`--probe-media FILE` adds `-drive file=FILE,media=cdrom,readonly=on` right
after the ISO `-cdrom`. The media is an ISO labelled `MAQUI_PROBE` that holds
`probe.sh` (`xorriso -as mkisofs -V MAQUI_PROBE -o probe.iso DIR`); the live
image's `maqui-autorun` service mounts it, runs the script on the console and
powers off. It must not be bootable, so firmware keeps booting the ISO. `run`
also records it as a manifest input. The shipped R1 probe set is
`tests/fixtures/probes/live-r1.sh`: root user, kernel release, `dhcpcd`
started, a default IPv4 route within 30 seconds, DNS for
`repo.maquilinux.org` and an HTTPS fetch of the 26.4 `repomd.xml`; it needs
`--net user`. The R1.6 set is `tests/fixtures/probes/signed-r1.sh` (five
markers, `--expect 5`, `--net user`): the media also holds `unsigned.rpm`,
`altered.rpm`, `untrusted.rpm`, `trusted.rpm` and `public-package`; probes 1-3
require `dnf5 --disable-repo='*' --setopt=localpkg_gpgcheck=1 install` to
refuse each bad fixture for a signature or digest reason, probe 4 installs the
trusted one and probe 5 installs the named public package. The guest must
already trust the release key, and must not trust the untrusted fixture key.

### plan

Prints the exact qemu command, one argument per line:

```
timeout
--signal=TERM
--kill-after=5s
300s
qemu-system-x86_64
-no-user-config
-machine pc
-accel kvm
-m 2G
-smp 2
-cdrom /path/to.iso
-boot order=d
-display none
-monitor none
-serial file:/evidence/dir/serial.log
-nic none
-no-reboot
```

The emulator binary is `arch_qemu_system` for the selected architecture. No
disks, shares or hostfwd are ever passed.

### parse

Parses a serial log for the marker protocol (below) and prints one line per
found probe (`probe <n> exit <code>`) followed by `shutdown clean` or
`shutdown missing`. It exits `0` only when every expected probe (`--expect N`)
is present with exit `0` and shutdown is clean; `1` on a guest failure; `2` on
a malformed marker or usage error.

### run

Executes the plan, records the qemu exit status (`124` is a timeout, which is
never success even if the probes passed), parses the serial log, and writes an
evidence manifest with `scripts/evidence-manifest.sh` (`kind=test`,
`stage=R1`, `role=qualifier`, `odd-task=cli-mvp/T2` unless `--stage` and
`--odd-task` say otherwise). The manifest records the
ISO as an input, the serial log as an artifact, and one check each for the
qemu exit status, every probe and shutdown. `MQL_EVIDENCE_NOW` is honored for
deterministic tests.

## Marker protocol

Each probe the guest runs prints one line:

```
MAQUI_PROBE_<n>_EXIT:<code>
```

`<n>` is the 1-based probe number and `<code>` is its numeric exit status. The
parser:

- tolerates CRLF line endings;
- ignores the echoed command line (the marker text appears in the echo before
  it is expanded, so only a line where the marker plus a numeric code stands
  alone or ends the line is counted);
- treats a marker without a numeric code as malformed, not a hang;
- detects clean shutdown by the `reboot: Power down` line;
- never depends on a specific failure message, only on the numeric code.

## What this proves — and what it does not

This harness proves that a built ISO boots under QEMU, that the guest's probes
all ran to completion with exit `0`, and that the guest shut down cleanly. It
does **not** prove network reachability, TLS trust, or signed-install behavior:
those are later work and will arrive as additional probes, not by weakening
the current protocol.
