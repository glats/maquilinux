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

Every block runs on the builder, in `~/maqui-unify`, unless it says `rog`. Pick one lane first. The two lanes differ only in four variables, so every later block is identical:

| | Development lane | Release lane |
| --- | --- | --- |
| ISO | unsigned, `MQL_COMPOSE_UNSIGNED=1` | signed candidate, gpgcheck on |
| `EVD` (evidence directory) | `$EV/dev` | `$EV` |
| `SUF` (odd-task suffix) | `-dev` | empty |
| Closes a stage | never | when every check passes |

```bash
set -o pipefail
cd ~/maqui-unify
SESSION="$HOME/maqui-unify-builder-28ba563"
EV="$SESSION/evidence"
export MQL_OVMF_CODE=/run/current-system/sw/share/qemu/edk2-x86_64-code.fd
export MQL_OVMF_VARS=/run/current-system/sw/share/qemu/edk2-i386-vars.fd
```

Development lane:

```bash
EVD="$EV/dev"; SUF="-dev"; mkdir -p "$EVD"
ISO="$EVD/maquilinux-26.4-live-console-x86_64.iso"
```

Release lane:

```bash
EVD="$EV"; SUF=""
ISO="$PWD/out/maquilinux-26.4-live-console-x86_64.iso"
```

Build the ISO of the lane first. Development: `sudo -n env MQL_COMPOSE_UNSIGNED=1 ./mql release iso live-console`, then `cp out/maquilinux-26.4-live-console-x86_64.iso "$EVD/"` and the manifest beside it. Release: `sudo -n ./mql release iso live-console`; its manifest must show `packages-signed` 0. Record the volume ID and both boot images before any guest runs: `nix shell nixpkgs#xorriso -c xorriso -indev "$ISO" -pvd_info -report_el_torito plain` shows `MAQUILINUX_2604`, and `nix shell nixpkgs#xorriso -c xorriso -indev "$ISO" -find /LiveOS/squashfs.img` finds the image.

Every run below ends with `scripts/evidence-manifest.sh validate <manifest>` and passes only when it exits 0 and the manifest says `"result": "pass"`.

### What each result can close

| Stage | Development lane result | Release lane result that closes it |
| --- | --- | --- |
| R1.5 legacy split | Never closes; may exercise the probe | Signed split RPMs, isolated legacy overlay, transaction log with GPG checking on |
| R1.6 signed install | Cannot run: the trusted fixture needs the release key that carries the automation subkey | Signed ISO: probes 1-5 exit 0 (three bad fixtures refused, trusted and public installs succeed) |
| R1.7 hybrid boot | `r17-*` under `$EV/dev`, evidence only | `r17-bios` and `r17-uefi` under `$EV`, `--expect 6`, both pass on the signed ISO |
| R2.6 install matrix | `r26-*` under `$EV/dev`, evidence only | 8 of 8 profiles pass on the signed ISO |
| R2.7 upgrade drill | `--unsigned` run, evidence only | Signed fixtures, `gpgcheck=1`, manifest passes |
| R2.8 recovery drill | Evidence only | Disk from a signed-ISO install, manifest passes |
| R3 OCI rootfs | Not applicable | Compose with gpgcheck on |

Development evidence can show that a harness and an image work; it never closes a stage because its packages were not signature-checked. The trusted fixture in R1.6 is signed by the automation subkey, so the release ISO must carry the release key bundle that includes that subkey: replace `SOURCES/RPM-GPG-KEY-maquilinux` with the public bundle printed by the key ceremony, rebuild and reinstall `maquilinux-release`, then compose the ISO.

### R1.7: hybrid boot, bios and uefi

```bash
mkdir -p "$EV/live-probe-media"
cp tests/fixtures/probes/live-r1.sh "$EV/live-probe-media/probe.sh"
nix shell nixpkgs#xorriso -c xorriso -as mkisofs -V MAQUI_PROBE -o "$EV/live-probe.iso" "$EV/live-probe-media"
for firmware in bios uefi; do
  RUN=$(mktemp -d "$EVD/r17-$firmware.XXXXXX")
  scripts/vm-probe.sh run --iso "$ISO" --evidence "$RUN" --expect 6 --manifest "$RUN/manifest.json" --net user --firmware "$firmware" --probe-media "$EV/live-probe.iso" --stage R1 --odd-task "master-plan/R1.7$SUF" || break
  scripts/evidence-manifest.sh validate "$RUN/manifest.json" || break
done
```

`live-r1.sh` prints six markers (root, kernel, `dhcpcd` started, default route, DNS, HTTPS repo fetch), so `--expect 6` and `--net user` are required. `scripts/promote.sh` accepts only RPM candidate sets, so ISO qualification is judged by these manifests, not by promotion.

### R2.6: install matrix, eight profiles

Profiles are the directories of `tests/fixtures/answers/`: `bios-ext4-plain`, `bios-ext4-luks`, `bios-btrfs-plain`, `bios-btrfs-luks` and the four `uefi-` twins. The harness replaces the `@@ROOT_HASH@@` and `@@USER_HASH@@` placeholders with hashes of random passwords it discards, and writes a throwaway `luks.pass` for the LUKS profiles into the evidence copy `$RUN/answers/`. Nothing secret is committed.

```bash
for firmware in bios uefi; do
  for fs in ext4 btrfs; do
    for encryption in plain luks; do
      profile=$firmware-$fs-$encryption
      RUN=$(mktemp -d "$EVD/r26-$profile.XXXXXX")
      nix shell nixpkgs#xorriso -c scripts/vm-install.sh run --iso "$ISO" --firmware "$firmware" --answers "tests/fixtures/answers/$profile" --evidence "$RUN" --odd-task "master-plan/R2.6$SUF"
      scripts/evidence-manifest.sh validate "$RUN/manifest.json"
    done
  done
done
```

Each profile expects eight probe markers (`expect` file) after two boots; a failed install skips its boots. Run this only after R1.7 passes on the same ISO.

### R2.7: upgrade drill

Release lane (the first run exits 3 until the fixtures are signed; signed fixtures are reused, not rebuilt):

```bash
scripts/vm-upgrade-drill.sh run --iso "$ISO" --firmware bios --answers tests/fixtures/answers/bios-ext4-plain --evidence "$EVD/r27" --odd-task "master-plan/R2.7$SUF"
```

On `rog`, sign each snapshot with the unattended automation key (`batch-sign-rpms.sh` pushes the signed RPMs back into the same builder directories), then run the command again on the builder:

```bash
MQL_SIGN_REPO=thinkcentre.lan:/home/glats/maqui-unify/RPMS/upgrade-snapshots/A scripts/batch-sign-rpms.sh --channel testing noarch
MQL_SIGN_REPO=thinkcentre.lan:/home/glats/maqui-unify/RPMS/upgrade-snapshots/B scripts/batch-sign-rpms.sh --channel testing noarch
```

Development lane: add `--unsigned` and skip the signing step. See `docs/upgrade-drill.md`.

### R2.8: recovery drill

The drill needs an installed disk that may be booted again, so install a dedicated plain disk with a larger boot allowance, then run the drill on a copy of it:

```bash
BASE=$(mktemp -d "$EVD/r28-base.XXXXXX")
nix shell nixpkgs#xorriso -c scripts/vm-install.sh run --iso "$ISO" --firmware bios --answers tests/fixtures/answers/bios-ext4-plain --evidence "$BASE" --boots 1 --max-boots 4 --odd-task "master-plan/R2.8-setup$SUF"
nix shell nixpkgs#xorriso -c scripts/vm-recovery-drill.sh run --iso "$ISO" --firmware bios --answers "$BASE/answers" --evidence "$EVD/r28" --disk "$BASE/disk.qcow2" --odd-task "master-plan/R2.8$SUF"
scripts/evidence-manifest.sh validate "$EVD/r28/manifest.json"
```

The rescue probe changes the disk it is given, which is why the drill runs against the dedicated `$BASE` disk. See `docs/recovery-drill.md`.

### R1.6: signed install

Release lane only. Build the unsigned fixture on the builder using the fixture spec of the repository, with a generated source archive:

```bash
cp tests/fixtures/specs/maqui-upgrade-probe.spec SPECS/
T=$(mktemp -d); mkdir "$T/maqui-upgrade-probe-1"
printf '#!/bin/sh\necho 1\n' > "$T/maqui-upgrade-probe-1/probe.sh"
tar -czf SOURCES/maqui-upgrade-probe-1.tar.gz -C "$T" maqui-upgrade-probe-1; rm -rf "$T"
sudo -n ./mql build maqui-upgrade-probe --define 'probe_version 1'
M="$EV/signed-probe-media"; mkdir -p "$M" "$SESSION/fixture-sign/noarch/testing"
cp RPMS/noarch/maqui-upgrade-probe-1-1.m264.noarch.rpm "$M/unsigned.rpm"
cp "$M/unsigned.rpm" "$SESSION/fixture-sign/noarch/testing/trusted.rpm"
cp tests/fixtures/probes/signed-r1.sh "$M/probe.sh"
```

On `rog`, sign the trusted copy with the unattended automation key (`mql.local` holds `MQL_SIGN_FINGERPRINT`, `MQL_SIGN_GNUPGHOME`, `MQL_SIGN_UNATTENDED=1`), then make the untrusted copy with a throwaway key that is created and removed inside one subshell. The throwaway key is test material only; it is never imported into the guest:

```bash
MQL_SIGN_REPO=thinkcentre.lan:/home/glats/maqui-unify-builder-28ba563/fixture-sign scripts/batch-sign-rpms.sh --channel testing noarch
scp thinkcentre.lan:maqui-unify-builder-28ba563/evidence/signed-probe-media/unsigned.rpm untrusted.rpm
(
  set -e
  U=$(mktemp -d); trap 'GNUPGHOME="$U" gpgconf --kill gpg-agent; rm -rf "$U"' EXIT
  export GNUPGHOME="$U"
  gpg --batch --pinentry-mode loopback --passphrase '' --quick-generate-key 'Untrusted Fixture <fixture@invalid>' rsa2048 sign 1d
  F=$(gpg --batch --with-colons --list-keys | awk -F: '$1=="fpr" {print $10; exit}')
  V4=; rpmsign --version | grep -q 'RPM version 6' && V4=--rpmv4
  rpmsign $V4 --define "_gpg_path $U" --define "_gpg_name $F" --define "_openpgp_sign_id $F" --define "_gpg_sign_cmd_extra_args --batch --pinentry-mode loopback --passphrase ''" --resign untrusted.rpm
)
scp untrusted.rpm thinkcentre.lan:maqui-unify-builder-28ba563/evidence/signed-probe-media/untrusted.rpm
scp thinkcentre.lan:maqui-unify-builder-28ba563/fixture-sign/noarch/testing/trusted.rpm thinkcentre.lan:maqui-unify-builder-28ba563/evidence/signed-probe-media/trusted.rpm
```

Back on the builder, derive the altered copy from the trusted one, name a public package that the ISO does not contain (the probe fails if it is already installed), and run the guest:

```bash
cd "$M"
python3 -c 'from pathlib import Path; d = bytearray(Path("trusted.rpm").read_bytes()); d[-1] ^= 1; Path("altered.rpm").write_bytes(d)'
printf '%s\n' "$MAQUI_E2E_PUBLIC_PACKAGE" > public-package
cd ~/maqui-unify
nix shell nixpkgs#xorriso -c xorriso -as mkisofs -V MAQUI_PROBE -o "$EV/signed-probe.iso" "$M"
RUN=$(mktemp -d "$EV/r16.XXXXXX")
scripts/vm-probe.sh run --iso "$ISO" --evidence "$RUN" --expect 5 --manifest "$RUN/manifest.json" --net user --firmware bios --probe-media "$EV/signed-probe.iso" --stage R1 --odd-task master-plan/R1.6
scripts/evidence-manifest.sh validate "$RUN/manifest.json"
```

`MAQUI_E2E_PUBLIC_PACKAGE` is a name from `$EV/dev/seed-report.tsv` that is absent from the live-console package list. The guest trusts the keys that `maquilinux-release` imported into its rpm database; the untrusted fixture key is not among them, which is what probe 3 proves.

### R1.5: legacy split transaction

Release lane only. `$EV/legacy-split-probe.sh` is a builder-local file that is not in the repository; check it against the isolated legacy overlay before use. After the signed split RPMs and their dependency closure are in the candidate, import the release key into the disposable overlay and run the transaction with GPG checking on. Each `chroot --mount` takes a base snapshot first.

```bash
export MQL_ROOTFS="$SESSION/legacy"
./mql chroot --mount
./mql chroot --exec 'rpm --import /mnt/workspace/SOURCES/RPM-GPG-KEY-maquilinux'
cp "$EV/legacy-split-probe.sh" ./legacy-split-probe.sh
./mql chroot --exec 'sh /mnt/workspace/legacy-split-probe.sh' | tee "$EV/legacy-transaction.log"
./mql chroot --umount
unset MQL_ROOTFS
```

### R3: OCI rootfs

Release lane only, with the signed candidate indexed and trusted: `sudo -n ./mql release compose oci-openrc`. The local rootfs is `$SESSION/build/merged/var/tmp/maqui-compose/oci-openrc`. Do not publish or push it.

### Candidate preparation and signing

Seed, build and sign as described in the unblock plan: seed the stable channel with `scripts/seed-candidate.sh --source https://repo.maquilinux.org/linux/maquilinux/26.4/x86_64/stable --dest RPMS/x86_64 --keys SOURCES/RPM-GPG-KEY-maquilinux-2026-06-legacy,SOURCES/RPM-GPG-KEY-maquilinux-security-legacy,SOURCES/RPM-GPG-KEY-maquilinux --report "$EV/seed-report.tsv"`, then `./mql repo update all`. Build only changed or missing specs with an explicit chain and no `--skip-built`, because seeded RPMs match by name only. Sign the candidate on `rog` with `MQL_SIGN_REPO=thinkcentre.lan:/home/glats/maqui-unify-builder-28ba563/candidate scripts/batch-sign-rpms.sh --channel testing x86_64` (and `noarch`), then `scripts/verify-repo-signatures.sh --expect "$MQL_SIGN_FINGERPRINT"` on the pulled tree. The automation key is created once by `scripts/release-key-ceremony.sh add-autosign-subkey` and is never handled by agents.
