# vm-install.sh

The R2 install harness. It installs a built live ISO onto a blank virtual disk
with the unattended installer (`maqui-install`), then boots the installed disk
and checks the guest's probe markers. It records one evidence manifest for the
whole run.

## Who runs it

Only the **qualifier** role runs this harness, on a trusted host with QEMU and
KVM. Workers and CI cannot run QEMU: `tests/vm-install.bats` exercises it
against fake `qemu-system-x86_64`, `qemu-img`, `xorriso`, `openssl` and
`timeout` commands on `PATH`. The guests are disposable. The harness only ever
writes the virtual disk it creates; it never touches a real block device.

## Usage

```
vm-install.sh run --iso ISO --firmware bios|uefi --answers DIR --evidence DIR
    [--disk-size 20G] [--net none|user] [--boots N] [--skip-install]
    [--manifest FILE] [--timeout S] [--memory M] [--cpus C] [--arch A]
    [--odd-task T] [--max-boots N]
```

Exit codes: `0` success, `1` guest failure, `2` usage or malformed input.
Defaults: `--disk-size 20G`, `--net none`, `--boots 2`, `--timeout 600` (per
phase), `--memory 2G`, `--cpus 2`, manifest `<evidence>/manifest.json`.

UEFI needs `MQL_OVMF_CODE` and `MQL_OVMF_VARS`, exactly as described for
`scripts/vm-probe.sh` in `docs/vm-probe.md`; a missing one is exit `2`. The
variable store is copied to `<evidence>/OVMF_VARS.fd` once per install and
shared by every phase, so the boot entry the installer wrote survives to the
disk boots.

## Phases

1. **Install.** `qemu-img create -f qcow2 <evidence>/disk.qcow2 <size>`; an
   answers ISO labelled `MAQUI_ANSWERS` is built from the evidence copy of the
   answers; `/boot/vmlinuz`, `/boot/initramfs.img` and the volume ID are
   extracted from the ISO with `xorriso`. qemu then boots the kernel directly
   with `root=live:CDLABEL=<VOLID> rd.live.image console=tty0
   console=ttyS0,115200 maqui.autoinstall`, the ISO and the answers media as
   cdroms and the disk as `if=virtio`. The live image's `maqui-autorun` runs
   `maqui-install --config /run/maqui-answers/install.conf`, prints
   `MAQUI_PROBE_1_EXIT:<rc>` and powers off. One marker is expected.
2. **Disk boots.** N boots with only the disk attached (`-boot order=c`). Each
   must print the number of markers declared in `DIR/expect` and power off
   cleanly. A failed install skips the boots.

`--max-boots N` (default `--boots`) is the boot allowance baked into the
installed probe: the boot counter may reach `N`. Use it when the disk will be
booted again later, as the recovery drill does.

`--skip-install` runs only the disk boots on the existing
`<evidence>/disk.qcow2` and reuses the evidence copy of the answers (and so
the passphrase the disk was encrypted with); without the disk it exits `2`.

Marker parsing is `scripts/vm-probe.sh parse`; a qemu exit of `124` (timeout)
is a failure whatever the serial log says.

## Answers

`DIR` holds `install.conf` and `expect` (the probe count, a single number).
The templates in `tests/fixtures/answers/` cover `{bios,uefi}-{ext4,btrfs}-
{plain,luks}`; they set `SERIAL_CONSOLE=yes`, `POWEROFF=yes`,
`YES_WIPE=/dev/vda`, `DISK=/dev/vda` and
`PROBE_SCRIPT=/run/maqui-answers/probe.sh`.

The harness works on a copy in `<evidence>/answers/`, never on `DIR`:

- `@@ROOT_HASH@@` and `@@USER_HASH@@` become `openssl passwd -6` hashes of
  random passwords that are generated, hashed and dropped. No real hash or
  password is ever committed.
- With `ENCRYPT=yes` and no `luks.pass` in `DIR`, a throwaway passphrase is
  generated into the copy (mode `0600`, no trailing newline). The answers ISO
  carries it for `maqui-install`, which reads
  `LUKS_PASSPHRASE_FILE=/run/maqui-answers/luks.pass`.
- `expect.env` records `FS`, `HOSTNAME`, `USER_NAME`, `ZRAM`, `ENCRYPT` and
  `BOOTS` from `install.conf` and the command line. Unless `DIR` brings its own
  `probe.sh`, `probe.sh` is `tests/fixtures/probes/installed-r2.sh` with those
  values bundled below its first line, because the installer copies only the
  script to `/etc/local.d/90-maqui-probe.start`.

## Installed-system probe

`tests/fixtures/probes/installed-r2.sh` prints eight markers and powers off:
root filesystem type matches `FS`; `findmnt --verify`; hostname; `USER_NAME`
exists and is in `wheel`; `/dev/zram0` in `swapon` (`ZRAM=yes`);
`/dev/mapper/maqui-root` exists (`ENCRYPT=yes`); `dnf5 --version`; and
`/var/lib/maqui-probe/boot-count`, incremented on every boot and required not
to exceed `BOOTS`, so the second boot sees `2` and proves state persisted.

## Encrypted installs

With `ENCRYPT=yes` the disk boots stop at the LUKS prompt. Each boot uses
`-serial pipe:<evidence>/boot-<k>/serial`; a background reader copies
`serial.out` to `serial.log` and, each time a new line contains `passphrase`,
writes the passphrase from `luks.pass` plus a newline to `serial.in`. The
pipes are removed after the boot and the reader never outlives the run.

## Evidence

`kind=test`, `stage=R2`, `role=qualifier`, `odd-task=master-plan/R2.6` (override
with `--odd-task`, for example `master-plan/R2.6-dev` for the unsigned
development lane). The
ISO is an input and every serial log an artifact. Checks per phase
(`install`, `boot-<k>`): `<phase>-qemu-exit`, `<phase>-probe-<n>` and
`<phase>-shutdown`. The answers, hashes and passphrase are never recorded in
the manifest. Layout under `<evidence>`: `disk.qcow2`, `answers/`,
`answers.iso`, `vmlinuz`, `initramfs.img`, `OVMF_VARS.fd` (uefi),
`install/serial.log`, `boot-<k>/serial.log`, `manifest.json`.

## What this does not prove

It proves an install completes and the installed disk boots and passes its
probes under QEMU with the given firmware. It does not exercise Secure Boot,
real hardware, or the repository and signing chain.
