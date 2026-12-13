# R2 Recovery Drill

The recovery drill tests disaster recovery: booting the live ISO in probe mode
with an installed disk attached, performing rescue operations (deleting
grub.cfg and reinstalling the bootloader), then booting the repaired disk and
verifying R2.5 probes pass.

## Prerequisites

- A built live ISO (`--iso`)
- An installed disk image (`--disk`) — typically produced by a prior
  `vm-install.sh run`
- An answers directory with `install.conf` (`--answers`)
- The `maqui-install` binary with `--rescue` support in the live ISO

## Running the Drill

```bash
scripts/vm-recovery-drill.sh run \
    --iso /path/to/maqui-live.iso \
    --firmware bios \
    --answers tests/fixtures/answers/bios-ext4-plain \
    --evidence evidence/recovery-drill \
    --disk /path/to/installed-disk.qcow2 \
    --arch x86_64
```

`--odd-task T` (default `master-plan/R2.8`) labels every manifest the drill
writes; use `master-plan/R2.8-dev` for the unsigned development lane. For an
encrypted install pass `--answers <install-evidence>/answers`, the evidence
copy that holds the passphrase the disk was encrypted with.

### Dry Run

To see the exact commands without executing:

```bash
scripts/vm-recovery-drill.sh run --dry-run \
    --iso /path/to/maqui-live.iso \
    --firmware bios \
    --answers tests/fixtures/answers/bios-ext4-plain \
    --disk /path/to/installed-disk.qcow2
```

## What the Drill Does

1. **Builds probe media** (`probe-media.iso`) containing a probe that:
   - Probe 1: Runs `maqui-install --rescue --disk /dev/vda --exec 'rm /boot/grub/grub.cfg'`
   - Probe 2: Runs `maqui-install --rescue --disk /dev/vda --reinstall-bootloader`
2. **Boots live ISO in probe mode** with the installed disk attached:
   - Uses `vm-probe.sh run` with `--probe-media` and `--disk`
   - The probe media is attached as a second CD-ROM
   - The installed disk is attached as a virtio drive (`/dev/vda` in guest)
   - Expects 2 probes, records manifest at `evidence/recovery-drill/probe/manifest.json`
3. **Boots the repaired disk** via `vm-install.sh run --skip-install`
   (`<evidence>/boot/disk.qcow2` is a symlink to `--disk`):
   - Reuses the same ISO, firmware, answers
   - Runs R2.5 installed-system probes (8 probes)
   - Records manifest at `evidence/recovery-drill/boot/boot-1/serial.log`
4. **Emits combined evidence manifest** at `evidence/recovery-drill/manifest.json` with:
   - Stage: R2
   - Role: qualifier
   - Odd-task: master-plan/R2.8
   - Inputs: ISO, disk image, probe media
   - Artifacts: serial logs from probe and boot phases
   - Checks: qemu-exit, probe-1..2 (recovery), probe-1..8 (R2.5), shutdown

## Expected Evidence

A passing manifest has:
- `"result": "pass"`
- Recovery probes 1 and 2 exit 0
- R2.5 probes 1-8 exit 0
- Clean shutdown recorded for both phases
- QEMU exit 0 for both phases

## Probe Media

The probe media is a minimal ISO (volume label `MAQUI_PROBE`) containing only
`probe.sh` with the two rescue operations. It is built on-the-fly using
`xorriso -as mkisofs -V MAQUI_PROBE`.

## Disk Image

The `--disk` argument must point to an existing qcow2 disk image with a
Maqui Linux installation. This is typically the `disk.qcow2` produced by
`vm-install.sh run` (without `--skip-install`).

The disk is attached as a virtio block device, which appears as `/dev/vda`
inside the guest.