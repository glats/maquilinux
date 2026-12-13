# Support Matrix

This document defines what the Maqui Linux project officially supports, the
qualification state of each tier, and the scope for forks and derivatives.

## Official support

| Target | Firmware | Storage | Status |
|--------|----------|---------|--------|
| x86_64 | BIOS and UEFI without Secure Boot | QEMU/KVM virtio, AHCI, NVMe | Qualified in QEMU; bare metal unqualified |
| i686 | Multilib only | N/A (no installer) | Built as multilib compatibility layer |

**Secure Boot** is planned as R4c work and has not been delivered.

**Bare metal** is unqualified until a named hardware profile passes the R2.6
install matrix (`scripts/vm-install.sh` with the answer fixtures in
`tests/fixtures/answers/{bios,uefi}-{ext4,btrfs}-{plain,luks}/`). No bare-metal
profile has been qualified. The ThinkCentre USB disk labelled `maquilinux` is
backup media and is never an install target.

**i686** is a multilib compatibility layer only. There is no i686 installer
and no i686 ISO or rootfs image is produced.

**Derivatives and forks** may add other init systems or architectures (for
example aarch64). The Maqui Linux team does not build, test, sign, publish or
ship those targets. Fork scope is documented in `docs/PORTING.md`.

## Qualification state

All official claims above are backed by repository evidence (spec files, test
fixtures, and the install harness at `scripts/vm-install.sh`). No
qualification has been run on real hardware. The QEMU matrix is defined by
the harness and fixtures but has not been executed in a trusted qualification
run. This document makes no claim of unrun qualification.

## Reference commands and fixtures

- Install harness: `scripts/vm-install.sh`
- Answer fixtures: `tests/fixtures/answers/bios-ext4-plain/`,
  `tests/fixtures/answers/bios-ext4-luks/`,
  `tests/fixtures/answers/bios-btrfs-plain/`,
  `tests/fixtures/answers/bios-btrfs-luks/`,
  `tests/fixtures/answers/uefi-ext4-plain/`,
  `tests/fixtures/answers/uefi-ext4-luks/`,
  `tests/fixtures/answers/uefi-btrfs-plain/`,
  `tests/fixtures/answers/uefi-btrfs-luks/`
- Installed-system probe: `tests/fixtures/probes/installed-r2.sh`
- VM probe harness: `scripts/vm-probe.sh`