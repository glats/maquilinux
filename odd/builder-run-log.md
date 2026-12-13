# Builder run: feat/unify-installable

Builder checkout: `thinkcentre.lan:~/maqui-unify`, cloned from the pushed branch at `28ba56357b1a9579d8e1e699e0199363b7c6bfdd`. Mutable build state and raw logs are under `~/maqui-unify-builder-28ba563`; `EV` below is that directory's `evidence/` subdirectory. No changes were made to the old checkout, its active chroot, physical block devices, the USB backup disk, existing backups, DNS, nginx, or any publisher.

## Command log

| Commands | Result |
| --- | --- |
| `ssh -o BatchMode=yes -o ConnectTimeout=8 thinkcentre.lan` preflight: checkout presence, tool paths, mount layout, `stat`, `df -h`, KVM access, read-only runner state and old `mql.local` path settings | Initial glob hit remote zsh's no-match rule; Bash preflight succeeded. Home and canonical rootfs lie on host XFS, not USB. KVM is readable/writable; QEMU and Nix are available. The old checkout is bound to the existing overlay; its runner is auto-restarting. The canonical local RPM repo was empty. Only path settings were examined in the old config; it was not copied. |
| `git clone --single-branch --branch feat/unify-installable https://github.com/glats/maquilinux.git maqui-unify`; `git rev-parse HEAD`; `git branch --show-current` | Exit 0; isolated checkout and pushed revision identified above. |
| `mkdir` isolated snapshots, build/legacy overlays, evidence and RPM output directories; configure isolated `mql.local`; reject USB auto-detection mountpoints with `mountpoint -q` | Only the new scratch area and checkout were created/configured. |
| `sudo -n MQL_ROOTFS=/mnt/maquilinux ./mql backup snapshot create pre-builder-session` | **Verified:** `~/maqui-unify-builder-28ba563/snapshots/20261212-222831-815121107-pre-builder-session`; `EV/backup-gate.log` has the success marker. Initial SSH deadline was 180 s, but the remote process continued. A 480 s `pidwait -p 146755` expired; process and manifest diagnostics confirmed Python verification was still running (227,985,955-byte manifest). The final bounded `pidwait` observed completion. The snapshot was never recreated or pruned. |
| `ln -s` verified snapshot `base` into the isolated build and legacy rootfs; `./mql chroot --mount`; `./mql chroot --exec 'mount --bind /mnt/workspace /workspace'` | Exit 0. The extra alias is only for the build launcher, which checks `/workspace`; the standard mql mount uses `/mnt/workspace`. `EV/build-mount.log`, `EV/build-bind.log`. |
| `./mql chroot --exec 'rpm -q maquilinux filesystem maquilinux-release maquilinux-macros ca-certificates udev dhcpcd dnf5 rpm gcc make pkgconf'` | Exit 2 because `filesystem` and `maquilinux-macros` are not installed. Baseline is `maquilinux-1-1.m264.noarch` plus `maquilinux-release-26.4-1.m264.noarch`, DNF5 5.3 and RPM 6; no fixture writes. `EV/baseline.log`. |
| `./mql chroot --exec` reading `BuildRequires` from the 20 selected specs and checking each with `rpm -q --whatprovides` | Exit 0; full map in `EV/missing-build-requires.log`. Notable gaps: macros for udev/dhcpcd/chrony/zram; `lvm2` and `argon2-devel` for cryptsetup; `lzo-devel` and `linux-api-headers` for btrfs-progs; `efivar-devel` for efibootmgr; `linux-pam-devel` for sudo/OpenSSH. The first PAM spec also required unavailable libselinux/audit providers. |
| Existence checks on the three `SOURCES/RPM-GPG-KEY-maquilinux*` source filenames and `curl -q … --max-time 8` metadata requests | Primary source filename exists; `RPM-GPG-KEY-maquilinux-2026-06-legacy` and `RPM-GPG-KEY-maquilinux-security-legacy` are absent. Existing source bytes/fingerprint were not inspected. HTTP 200 from `26.4/x86_64/{repodata,stable/repodata}/repomd.xml`, 404 from `testing/repodata/repomd.xml`. Availability does not prove RPM signatures. |
| `nix shell --max-jobs 0 --builders '' nixpkgs#bats nixpkgs#rpm nixpkgs#jq nixpkgs#xorriso nixpkgs#createrepo_c nixpkgs#squashfsTools -c …` | Transient tools available; no host profile installation. Initial 173-case focused Bats run: 77 pass / 96 fail; fixture Git repositories inherited signing and pinentry failed noninteractively. No real commit was attempted on the builder. Raw test output is retained locally on the builder and is not included in this log. |
| `GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null nix shell … -c bats tests/iso-compose.bats tests/vm-probe.bats tests/maqui-install.bats tests/vm-install.bats` | 131 pass / 1 fail. Only staging-order assertion failed due to locale collation. `LC_ALL=C` with the same fixture-only Git config and `bats --filter 'ISO is staged, squashed and mastered' tests/iso-compose.bats` passed (1/1). Total after targeted reruns: 173 distinct focused cases passed; no real repository commit signing was disabled. |
| `timeout 120s ./scripts/fetch-spec-sources.sh <package>` for ca-certificates, udev, dhcpcd, grub, linux, argon2, cryptsetup, lzo, btrfs-progs, dosfstools, efivar, efibootmgr, sudo, openssh and chrony | Exit 0 except udev/sudo/openssh/chrony (exit 1 on first bare local source after upstream download) and linux (124 at 54.7%). Logs: `EV/sources-<package>.log`. Local sudo/OpenSSH/chrony integration sources were present. |
| `curl -q --continue-at - … https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.17.9.tar.xz`; `xz -t`; `sha256sum` | Resumed successfully and XZ verified; `6d08803b953c509df48d44d3281ed392524321d8bb353eb21c0555790c8f8e06`, `EV/sources-linux-resume.log`. |
| HTTPS fetches of `udev-lfs-20230818.tar.xz` and `systemd-man-pages-258.1.tar.xz` from the LFS source index; `md5sum -c -`; `sha256sum` | Both matched the published LFS checksums. SHA-256 and exact filenames in `EV/sources-udev-lfs.log`. |
| `nix shell … nixpkgs#xorriso -c xorriso -as mkisofs -V MAQUI_PROBE -o "$EV/live-probe.iso" "$EV/live-probe-media"`; `xorriso -indev … -pvd_info`; `sha256sum` | Exit 0; volume ID `MAQUI_PROBE`; digest `6872ac0c4d463f81e99b1a6b3f678830e815125cb74996f59dd1f05cc6d30291`. This is the read-only probe CD, not a boot ISO. |
| Write legacy-preservation and signed-install probe scripts; `sh -n`; prepare unsigned fixture source archive and parse it with `rpmspec -P --define 'probe_version 1'` | Preserved as `EV/legacy-split-probe.sh`, `EV/signed-probe-media/probe.sh`, and `EV/fixture-rpm/`. Fixture parsed as `maqui-upgrade-probe` v1; upstream fixture changelog emits an existing weekday warning. No transactions or guest executions yet. |
| `sudo -n ./mql build filesystem` | Exit 1. Both gates verified (`20261212-224228-047717321-pre-filesystem`, `20261212-225616-770430009-post-filesystem`). RPM builder reached packaging and failed: `%install` created `/usr/lib64`, but `%files` did not own it. The correction adds only the omitted compatibility symlink. `EV/filesystem-build.log`. |
| `./scripts/fetch-spec-sources.sh linux-pam`; `sha256sum`; `tar -tf`, `tar -xOf` release build files | Linux-PAM 1.7.4 tar SHA-256 `c343f85891c6fbdd039599612a63144a4c6ebc1b74cad7cfd1e49315d67c0ab2`. It contains Meson with `audit` and `selinux` feature switches and no `configure`. Upstream omits `pam_sepermit.so` when SELinux is disabled. The spec uses the verified Meson flags, drops audit/SELinux requirements, removes the unavailable required SSH PAM module and exposes the packaged development headers/library to the existing consumers. Release unchanged. |
| `LC_ALL=C GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 nix shell … -c bats --filter 'Linux-PAM disables audit and SELinux' tests/r4a-specs.bats`; after correction, `bats tests/r4a-specs.bats`, `./mql lint spec SPECS/linux-pam.spec`, `./mql lint endpoints SPECS/linux-pam.spec` | New test RED on original spec, all 23 R4a tests GREEN after correction, scoped lint zero violations. |
| `./mql lint spec SPECS/filesystem.spec`; `bats tests/lint-fhs.bats`; `scp -B` three changed spec/test files to isolated checkout | Spec lint zero violations, 10 non-blocking architecture warnings; FHS tests 11/11 pass. Only `SPECS/{filesystem,linux-pam}.spec` and `tests/r4a-specs.bats` transferred. |
| `./mql chroot --exec 'rpm -q --whatprovides gcc meson ninja pkgconf bison flex libxcrypt-devel libcap-devel; meson --version; rpm --eval …'`; `sudo -n ./mql build linux-pam --arch=x86_64` | Exit 0, Meson 1.9.1, pre/post snapshots verified (`20261212-230018-976859958-pre-linux-pam`, `20261212-231323-273574851-post-linux-pam`). `RPMS/x86_64/linux-pam-1.7.4-1.m264.x86_64.rpm`, SHA-256 `57aaaae39c57717da12749d14ef0a61349d1c9cfbaf0dd87df3f25d5905d0c43`. `rpm -qp` confirmed `linux-pam-devel`, `pam_appl.h`, `pam.pc`, `pam_unix.so`, and absence of audit/SELinux-only modules. Host RPM FHS check returned 0 with RPM DB warnings; native `USER=root ./mql lint fhs` returned 0 without warnings after the first native invocation hit mql's unset `USER`. `EV/linux-pam-*.log`. |
| Local selective signed commit of `SPECS/linux-pam.spec` and `tests/r4a-specs.bats` using the commit tool | `4fa61d716432319f7c7ee774c17bbc48dc9f03b2`, no push. |
| `install` verified PAM RPM into private `pam-signing/x86_64/testing`; `sha256sum -c -` | Exit 0; staged bytes match the verified unsigned build. No signing command was run. |
| `sudo -n ./mql build filesystem` (corrected spec); native `rpm -qp`, `sha256sum`, `USER=root ./mql lint fhs` | Build exit 0; gates verified (`20261212-230935-015115559-pre-filesystem`, `20261212-232218-423588094-post-filesystem`). Native query confirmed `/usr/lib64 -> x86_64-linux-gnu`; payload FHS zero violations. RPM SHA-256 `a9f7cbf5fe94f5b8abc03cb183c666e7d4866750d882af6850a155b83eae2612`. Initial queued lint lacked `USER`; corrected lint passed without rebuilding. `EV/filesystem-{rebuild,payload,payload-native}.log`. |
| Local selective signed commit of `SPECS/filesystem.spec` using the commit tool | `3c245e3d378bda55dc02a4e5b3cd56aa34e20a98`, no push. |
| Stage corrected filesystem RPM under private `split-signing/x86_64/testing`; `sha256sum -c -`; `timeout 2700s sudo -n ./mql build maquilinux` | Staged bytes match the verified unsigned build. Legacy replacement package build started; `EV/maquilinux-{build,payload}.log`. |
| `timeout 2700s sudo -n ./mql build maquilinux-macros`, then ca-certificates | Independent trust prerequisites started. Logs under `EV/{maquilinux-macros,ca-certificates}-{build,payload}.log` as each step runs. |
| `timeout 3300s sudo -n ./mql build <spec> --arch=x86_64` for grub then linux; an independent ordered queue for argon2, lvm2, lzo, linux-api-headers, dosfstools and efivar | Private prereq builds started. Each spec runs the normal pre/post backup gate and any successful RPM is checked in the native chroot. `EV/<spec>-build.log` and the selected payload logs. |
| `./scripts/fetch-spec-sources.sh lvm2`; `sha256sum` on LVM2/sudo/OpenSSH/chrony upstream archives; `df -h`, `df -i` | Source digests captured in `EV/source-provider-digests.log`. Source archives present; 213 GiB and 229,377,192 inodes free on the isolated scratch filesystem. |
| `sudo -n ./mql release compose oci-openrc` | Exit 1 with GPG checking unchanged. DNF5 could not read `/mnt/repo/x86_64/repodata/repomd.xml`. No local rootfs exported. `EV/oci-compose.log`. |
| `./mql lint docs odd/builder-run-log.md` | One file, zero violations. |

## Stage gates

- **R1.5 — Not qualified.** A v1 baseline is available, but no complete, signed split candidate. The newest release package cannot be built until the maintainer supplies the required release public-key files. The preservation probe upgrades only the isolated legacy overlay and checks active account, config and log fixtures; it has not run a transaction.
- **R1.6 — User signing required.** R1.4's trusted re-sign run and a trusted live ISO were not evidenced. Negative-input media is prepared for an altered, unsigned and unrelated-key-signed copy of the same fixture alongside a trusted local control. The positive public repo package must be absent in the test ISO prior to install.
- **R1.7 — Input blocked.** Probe CD ready. No freshly composed signed hybrid ISO yet. `scripts/promote.sh` accepts only an RPM candidate set and cannot promote a live ISO/serial manifest; successful guest qualification will not by itself close that separate contract. No publication attempted.
- **R2.6 — Input blocked.** The install matrix requires the candidate ISO with the current installer stack. No disk has been created or attached. OVMF files exist under `/run/current-system/sw/share/qemu/` and the harness copies variables per guest.
- **R3 — Blocked at compose.** DNF5 could not open the candidate `repomd.xml`. Stage the signed local candidate and index it as below, then rerun compose. No OCI rootfs has been produced; no registry action is in scope.

## Resume commands

On the builder, from the safe checkout:

```bash
set -o pipefail
cd ~/maqui-unify
SESSION="$HOME/maqui-unify-builder-28ba563"
EV="$SESSION/evidence"
ISO="$PWD/out/maquilinux-26.4-live-console-x86_64.iso"
```

Maintainer-only trust steps: provision the three vetted public-key source files named by `SPECS/maquilinux-release.spec` in `~/maqui-unify/SOURCES/`; on `rog`, follow `docs/resign-procedure.md` for R1.4. For the **private** candidate, use `MQL_SIGN_REPO` pointing to a private `<arch>/testing` staging tree on `rog`, never the publisher. After review run `scripts/batch-sign-rpms.sh --dry-run --channel testing x86_64`, then `scripts/batch-sign-rpms.sh --channel testing x86_64`, then `scripts/verify-repo-signatures.sh --expect "$MQL_SIGN_FINGERPRINT" "$MQL_SIGN_REPO/x86_64/testing"`. Copy the audited candidate RPMs back to `~/maqui-unify/RPMS/x86_64`. Index only that private directory: `nix shell nixpkgs#createrepo_c -c createrepo_c --update "$PWD/RPMS/x86_64"`.

For **R1.5**, the legacy overlay needs to trust the candidate via the maintainer-approved bootstrap that retains GPG checking. If the release key is needed, the maintainer may run `./mql chroot --exec 'rpm --import /mnt/workspace/SOURCES/RPM-GPG-KEY-maquilinux'` after mounting the disposable overlay and verifying the fingerprint in `docs/key-migration.md`. After signed split RPMs and their dependency closure are in the private candidate:

```bash
export MQL_ROOTFS="$SESSION/legacy"
./mql chroot --mount
cp "$EV/legacy-split-probe.sh" ./legacy-split-probe.sh
./mql chroot --exec 'sh /mnt/workspace/legacy-split-probe.sh' | tee "$EV/legacy-transaction.log"
./mql chroot --umount
unset MQL_ROOTFS
```

For **R1.6**, build the unsigned fixture using SAFE, then make a trusted copy and an unrelated-key-signed copy on `rog`. Key custody and signing are user-run only:

```bash
cp "$EV/fixture-rpm/maqui-upgrade-probe.spec" SPECS/
cp "$EV/fixture-rpm/maqui-upgrade-probe-1.tar.gz" SOURCES/
sudo -n ./mql build maqui-upgrade-probe --define 'probe_version 1'
cp RPMS/noarch/maqui-upgrade-probe-1-1.m264.noarch.rpm "$EV/signed-probe-media/unsigned.rpm"
```

On the signer, make two copies of `unsigned.rpm` and sign them using separate maintainer-controlled keyrings. Do not import the unrelated key into the guest:

```bash
cp unsigned.rpm trusted.rpm
cp unsigned.rpm untrusted.rpm
GNUPGHOME="$MQL_SIGN_GNUPGHOME" rpmsign --define "_gpg_name ${MQL_SIGN_FINGERPRINT}!" --resign trusted.rpm
GNUPGHOME="$MQL_UNTRUSTED_FIXTURE_GNUPGHOME" rpmsign --define "_gpg_name ${MQL_UNTRUSTED_FIXTURE_FINGERPRINT}!" --resign untrusted.rpm
```

Transfer both signed fixtures back to `$EV/signed-probe-media/`. Derive a tampered payload from `trusted.rpm` and record an installed-image-absent RPM name from the audited public repository:

```bash
cd "$EV/signed-probe-media"
python3 -c 'from pathlib import Path; data = bytearray(Path("trusted.rpm").read_bytes()); data[-1] ^= 1; Path("altered.rpm").write_bytes(data)'
printf '%s\n' "$MAQUI_E2E_PUBLIC_PACKAGE" > public-package
cd ~/maqui-unify
nix shell nixpkgs#xorriso -c xorriso -as mkisofs -V MAQUI_PROBE -o "$EV/signed-probe.iso" "$EV/signed-probe-media"
RUN=$(mktemp -d "$EV/r16.XXXXXX")
scripts/vm-probe.sh run --iso "$ISO" --evidence "$RUN" --expect 5 --manifest "$RUN/manifest.json" --net user --firmware bios --probe-media "$EV/signed-probe.iso" --stage R1 --odd-task master-plan/R1.6
```

For **R1.7**, with a trusted candidate and a host `grub-mkrescue` with both platforms, run `sudo -n ./mql release iso live-console`. Use `xorriso -indev "$ISO" -pvd_info -report_el_torito plain` to record the volume ID and both boot images before running the two guests:

```bash
export MQL_OVMF_CODE=/run/current-system/sw/share/qemu/edk2-x86_64-code.fd
export MQL_OVMF_VARS=/run/current-system/sw/share/qemu/edk2-i386-vars.fd
for firmware in bios uefi; do
  RUN=$(mktemp -d "$EV/r17-$firmware.XXXXXX")
  scripts/vm-probe.sh run --iso "$ISO" --evidence "$RUN" --expect 6 --manifest "$RUN/manifest.json" --net user --firmware "$firmware" --probe-media "$EV/live-probe.iso" --stage R1 --odd-task master-plan/R1.7
  scripts/evidence-manifest.sh validate "$RUN/manifest.json"
done
```

For **R2.6**, only after the intended ISO is qualified:

```bash
for firmware in bios uefi; do
  for fs in ext4 btrfs; do
    for encryption in plain luks; do
      profile=$firmware-$fs-$encryption
      RUN=$(mktemp -d "$EV/r26-$profile.XXXXXX")
      nix shell nixpkgs#xorriso -c scripts/vm-install.sh run --iso "$ISO" --firmware "$firmware" --answers "tests/fixtures/answers/$profile" --evidence "$RUN"
    done
  done
done
```

For the **PAM-dependent package builds**, use the prepared private staging tree. On `rog`, with the maintainer's signing environment:

```bash
export MQL_SIGN_REPO=thinkcentre.lan:/home/glats/maqui-unify-builder-28ba563/pam-signing
scripts/batch-sign-rpms.sh --dry-run --channel testing x86_64
scripts/batch-sign-rpms.sh --channel testing x86_64
```

On the builder, copy the user-signed candidate into `RPMS/x86_64` (`cp "$SESSION/pam-signing/x86_64/testing/linux-pam-1.7.4-1.m264.x86_64.rpm" RPMS/x86_64/`), verify that the dedicated overlay trusts the maintainer-approved release public key, and keep local signature checking enabled:

```bash
./mql chroot --exec 'dnf5 --disable-repo="*" --setopt=localpkg_gpgcheck=1 install -y /mnt/repo/x86_64/linux-pam-1.7.4-1.m264.x86_64.rpm'
sudo -n ./mql build sudo --arch=x86_64
sudo -n ./mql build openssh --arch=x86_64
```

OpenSSH also needs the signed `maquilinux-macros` provider installed. Other observed package order constraints are `lvm2` and `argon2-devel` before cryptsetup, `linux-api-headers` and `lzo-devel` before btrfs-progs, and `efivar-devel` before efibootmgr. Sign and install providers in the isolated build overlay before dependent builds; do not turn off signature checking.

For **R3**, with signed private candidates already indexed and trusted: `sudo -n ./mql release compose oci-openrc`. The expected local rootfs is `$SESSION/build/merged/var/tmp/maqui-compose/oci-openrc`. Do not publish or push it.
