# Release Engineering

Stability: mostly-stable (changes with CI pipeline evolution)

## Pipeline Overview

The Maqui Linux release pipeline has three stages: build, ISO generation, and publish.

### Stage 1: Build (`build-rpms-v2.yml`)

A manual `workflow_dispatch` builds RPMs with `build-chain.sh` and runs package
acceptance tests. A failed build or acceptance test blocks candidate upload.
Same-repository pull requests validate spec syntax without entering the build
chroot. This workflow never signs or publishes RPMs.

### Stage 2: ISO (`iso.yml`)

Triggered manually or by a reusable workflow call. The `build-iso` job:

1. Sets up chroot overlay (bind mounts workspace + RPM repo)
2. Runs `mql release rootfs` -- installs all RPMs into chroot via dnf
3. Runs `mql release iso`, which checks its mastering tools in the build chroot
4. Generates SHA-256 and SHA-512 checksums
5. Uploads ISO as GitHub Actions artifact (90-day retention)

Publication is separate from the build. The `publish-iso.yml` workflow:

1. Downloads the `iso` artifact
2. Validates size (>500 MB), structure, and checksum
3. Rsyncs to the publisher at `/srv/glats/nginx/maquiroot/iso/latest/`
4. Archives to `iso/history/` with version name
5. Updates `index.json`
6. Verifies published file size

### Stage 3: Rootfs (`publish-rootfs.yml`)

Standalone workflow for promoting a backup rootfs to `download.maquilinux.org/latest/`.
Validates backup integrity and critical files before syncing. See `agent_docs/backup-flow.md`.

## Publish URLs

| URL | Purpose | Source workflow |
|-----|---------|-----------------|
| `https://repo.maquilinux.org` | Production RPM repository (DNF5) | Explicit promotion of qualified RPMs |
| `https://download.maquilinux.org/latest/` | Latest rootfs tarball | `publish-rootfs.yml` |
| `https://download.maquilinux.org/history/` | Rootfs archive | `publish-rootfs.yml` |
| `https://download.maquilinux.org/iso/latest/` | Latest live ISO | `publish-iso.yml` |
| `https://download.maquilinux.org/iso/history/` | ISO version archive | `publish-iso.yml` |

## Push vs Read Boundary

- **Push (internal)**: SSH + rsync from an authorized publisher, never from an RPM build job
- **Read (public)**: HTTPS via `repo.maquilinux.org` (RPMs), `download.maquilinux.org` (rootfs, ISO)

## Trigger Summary

| Event | ISO build | Publish | GitHub Release |
|-------|-----------|---------|----------------|
| Push to `master` | No (lint only) | No | No |
| Tag push `v*` | No | No | No |
| Build `workflow_dispatch` | If ISO build selected | No | No |
| Pull request | No | No | No |

## ISO Generation

The canonical builder is `lib/iso.sh` (`mql release iso [profile]`, default
`live-console`). It must run as root. `mql release compose <profile>` installs
`images/profiles/<profile>.list` (one package or `@group` per line) with `dnf5
--installroot` into `/var/tmp/maqui-compose/<profile>` of the build chroot from the
candidate repositories at `/mnt/repo/<arch>` and `/mnt/repo/noarch`, applies
the image services, then overlays `images/live/rootfs/`. The `maqui-autorun`
script comes from the `maqui-installer` package. The overlay records how to undo
itself in `/etc/maqui-live.files` (`restore <path>` or `rm <path>`).
Compose enables package signature checks on both candidate repositories, using
a `file://` URL for each `/etc/pki/rpm-gpg/RPM-GPG-KEY-*` in the build chroot (exit 1
if there are none). `MQL_COMPOSE_UNSIGNED=1` disables those checks for both
repositories. Run `mql repo update all` after changing either repository.

Install `squashfs-tools`, `grub` (BIOS and UEFI modules), `libisoburn`, and
`mtools` in the build chroot. The live profile needs `dracut` in its installroot.
`mql release iso` runs dracut in the installroot, then runs `mksquashfs` and
`grub-mkrescue` in the build chroot using a private staging directory under
`/var/tmp/maqui-iso`. It moves the completed ISO to
`out/maquilinux-<releasever>-<profile>-<arch>.iso` with volume ID
`MAQUILINUX_<YYMM>` and writes the `.sha256` and `.evidence.json` beside it.
A mastering failure leaves the previous ISO and its sidecars in place.
The manifest records `packages-signed` as 0 for a signed compose and 1 for an
unsigned one. `maqui-autorun` exists for disposable QEMU qualification only.

## Browser Console Demo Publication

The website demo boots whatever `console/manifest.json` names, so only a release
that passed a boot test may be named there. `./mql ci publish-iso` publishes a
console ISO only to the demo host: the evidence manifest must list
`images/profiles/live-console.list` as its only profile input. The demo host
comes from `MQL_DEMO_HOST` in `mql.local` or the `MQL_DEMO_HOST` repository
variable (`MQL_CI_DEMO_HOST` in the job), with no fallback to the publisher.
Without it, a console publish fails before contacting any host, without setting
`console_demo` or changing the manifest. A console ISO never writes `latest/`,
`history/maquilinux-<version>.iso`, the MATE checksum or the publisher index.
Other ISOs keep the latest and history publication and leave the demo unchanged.

On the runner it downloads the emulator from the website
(`MQL_DEMO_ASSETS_URL`, default `https://maquilinux.org/try-assets`) and checks
it against the published `SHA256SUMS`, then calls
`scripts/publish-console.sh <iso> <console-dir> <assets-dir>`, which extracts the
kernel and initramfs, boots the release in headless Chromium and runs basic
commands. The tested release, seeded from the local ISO, is uploaded to
`/srv/glats/nginx/maquiroot/iso/console/<version>-<sha8>/`, verified by SHA-256,
and `manifest.json` is then replaced atomically.

For a console ISO the demo release is the only output, so a boot or upload
failure sets the output `console_demo=failed`, prints `CONSOLE RELEASE NOT
PUBLISHED`, keeps the previous manifest and fails the job. A missing demo host
fails earlier, before contacting any host. Other ISOs report
`console_demo=skipped`. A dry run writes nothing.

The runner needs `chromium`, `node`, `xorriso`, `jq` and `curl` on `PATH` and
HTTPS access to the website. Console releases need `rsync` and SSH access to
the demo host; other ISOs need them to the publisher. A boot takes several
minutes (timeout `MQL_BOOT_TEST_TIMEOUT`, default 900 s). Old release
directories are not removed.

## Related Docs

- `agent_docs/build-workflow.md` -- Spec to RPM pipeline
- `agent_docs/backup-flow.md` -- Rootfs backup lifecycle
- `.github/workflows/iso.yml` -- ISO workflow definition
- `.github/workflows/publish-iso.yml` -- ISO publish workflow
- `.github/workflows/build-rpms-v2.yml` -- Build pipeline
- `.github/workflows/publish-rootfs.yml` -- Rootfs publish
- `lib/iso.sh` -- Canonical ISO builder
