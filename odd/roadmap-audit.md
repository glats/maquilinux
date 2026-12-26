# Maqui roadmap audit

2026-12-26. Source baseline: `62ece6b` on local `main`.

Read the [master plan](master-plan.md) for delivery criteria and the
[architecture decisions](../docs/DISTRO-ARCHITECTURE.md) for platform direction.
The [old roadmap](roadmap.md) is historical: CP33 supersedes it. Its CP32
resume pointer and the master plan's early stage labels are not current status.
This audit is an evidence snapshot, not a second task ledger.

## Evidence and limits

| Track | Evidence found | Qualification gap |
| --- | --- | --- |
| R1 Console | L7 records a signed candidate and installation in a clean root. L8 records Console ISO and rootfs composition. The retained `console-images.wp75PRaw` manifests identify both as R1 builder passes. The Console ISO digest in the manifest starts `2d5cf93d` and the rootfs digest starts `0d2fdfeb`. The delivery record lists the Console ISO in the public archive. | Match the archived ISO to retained bytes and guest evidence. The build manifests do not attest to BIOS/UEFI guest probes, signed DNF5 acceptance in a guest, or a persistent Console install. A local serial capture shows boot activity but does not bind all required results to the ISO digest. Check corresponding sources and rootfs delivery separately. |
| R2 Console installer and lifecycle | The [installer](../packages/maqui-installer/), [VM install harness](../scripts/vm-install.sh), [upgrade drill](../scripts/vm-upgrade-drill.sh), [recovery drill](../scripts/vm-recovery-drill.sh), and eight answer fixture sets exist. | No trusted per-case manifests for the complete BIOS/UEFI × ext4/btrfs × plain/LUKS matrix, or for signed upgrade and bootloader recovery, were identified in the evidence reviewed. [Support matrix](../docs/support-matrix.md) says “Qualified in QEMU” in its table but says the matrix has not run. Narrow that claim to evidence-backed configurations. |
| R4 MATE and Calamares | [MATE profile](../images/profiles/live-mate.list) and [Calamares settings](../packages/calamares/sources/calamares-settings-offline.conf) are tracked, with the disk guard before partitioning. L15 and the retained `ev-acceptance.txt` show QEMU UEFI, offline erase-disk installation with EFI and ext4 on one 30 GiB virtual disk, all 30 Calamares jobs, and three disk boots with persistence. Mission `282b0f40` rechecked the ISO digest and supporting evidence. The later delivery record lists this ISO as public; L15's “nothing published” describes the earlier run. | This covers ISO SHA-256 `1c0160828c85fb63d9ac1ea08176f91d9ef554acfd8002bdecb81c4b7da20907`, from candidate source `5286549`. It does not cover BIOS, Secure Boot, physical hardware or a rebuild from the package-layout cutover. L15's desktop package and signed-install snapshot gaps need checking against the current tree before assigning new builds. |
| R3 OCI | The [OpenRC profile](../images/profiles/oci-openrc.list), [OCI documentation](../docs/oci-openrc.md) and [offline tests](../tests/oci-openrc.bats) exist. | No verified image digest, clean container run or registry delivery was identified. The documented tag is not publication evidence. |
| Package layout and builder | The canonical [package layout](../docs/PACKAGE-LAYOUT.md) is in use after the cutover through `afdd239`. The Go [command](../cmd/maqui-build/) and its layout, inventory and graph packages are tracked. | The prototype is not evidence of a persistent queue, worker leases, immutable release inputs or parity with the production Bash build path. L15's legacy seed conflict and snapshot handling are separate from the layout migration. |

## Priority order

1. **Close the Console preview evidence gap.** Match the archived ISO to a
   retained digest and look for qualifier logs before running a VM. Run only
   missing BIOS and UEFI guest probes and the UEFI/GPT/ext4/plain Console
   install with two disk-only boots. Keep the R1.6 DNF5 trust result separate:
   prove acceptance of a trusted package and refusal of altered, unsigned and
   wrong-key RPMs in the guest. Record the ISO/rootfs/source set and delivery
   status independently. An isolated run and external release actions require
   their own scope and approval.
2. **Qualify upgrade and recovery after the first install.** Start with the
   same QEMU UEFI/ext4 baseline: apply a signed upgrade, reboot, recover the
   bootloader on a disposable disk, then reboot and rerun installed probes.
   Expand to the other R2.6 cases before claiming full matrix support. Track
   the legacy package split separately on a disposable copy with preservation
   and rollback evidence; it does not block a fresh compose.
3. **Consolidate MATE before adding another desktop.** Reuse L15 for the same
   ISO. Requalify the offline path when the image, installer or candidate set
   changes. Run a separate physical UEFI live test when the operator names a
   target and supplies an erasable USB stick; physical install needs an
   explicitly approved blank target as well. Follow the current architecture
   order: MATE regression, then Cinnamon, then multi-desktop profiles. The
   earlier Plasma-first table is historical.
4. **Qualify OCI as a parallel track after trusted inputs are available.**
   Record exact inputs and a manifest, run the image on a declared container
   runtime, and distinguish runtime acceptance from operator registry delivery.
   This work does not depend on bare-metal qualification.
5. **Continue the Go builder behind build-safety checks.** Verify the active
   rootfs and snapshot behavior before authorizing new build or install work.
   Compare the inventory and graph with the current build order before adding
   scheduler state and workers. Keep licensing, support lifetime and security
   response as explicit release decisions.

This review inspected the repository and retained records. It did not execute
new guests, builds, upgrades, recovery drills, physical writes or publication.
The existing global endpoint-lint finding on the MATE Polkit rule is tracked
separately from the roadmap's release evidence.
