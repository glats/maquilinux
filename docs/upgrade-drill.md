# R2 Upgrade Drill

The upgrade drill installs the ISO in QEMU, then proves `dnf5 upgrade` from
repository snapshot A (probe v1) to snapshot B (probe v2) and a full-system
upgrade from the candidate repository. It writes one evidence manifest.

## Quick path

Release lane (signed ISO, signed fixtures; the only run that can close R2.7):

```bash
scripts/vm-upgrade-drill.sh run \
    --iso out/maquilinux-26.4-live-console-x86_64.iso \
    --firmware bios \
    --answers tests/fixtures/answers/bios-ext4-plain \
    --evidence "$EV/r27" \
    --odd-task master-plan/R2.7
```

The first run builds the fixtures and exits `3` because they are unsigned.
Sign each snapshot and run the same command again; signed fixtures are reused,
never rebuilt:

```bash
MQL_SIGN_REPO=RPMS/upgrade-snapshots/A scripts/batch-sign-rpms.sh --channel testing noarch
MQL_SIGN_REPO=RPMS/upgrade-snapshots/B scripts/batch-sign-rpms.sh --channel testing noarch
```

Development lane (unsigned ISO): add `--unsigned --odd-task master-plan/R2.7-dev`.
The fixtures are not checked and the guest repositories use `gpgcheck=0`.

`--dry-run` prints the ordered plan and changes nothing.

## What the drill does

| Step | Action |
|------|--------|
| 1 | Copy `tests/fixtures/specs/maqui-upgrade-probe.spec` into `packages/<probe>/` (where `<probe>` is `maqui-upgrade-probe`) and generate missing tarballs under its `sources/` directory |
| 2 | `mql build maqui-upgrade-probe --define "probe_version N"` for N=1 (snapshot A) and N=2 (snapshot B); the noarch RPM is copied to `RPMS/upgrade-snapshots/<A\|B>/noarch/testing/` |
| 3 | `scripts/verify-repo-signatures.sh` on both snapshots (`--expect "$MQL_SIGN_FINGERPRINT"` when set); unsigned means exit `3` |
| 4 | `createrepo_c --update` on both snapshots; `sha256sum` of the fixture RPMs into `<evidence>/fixture-sha256.txt` |
| 5 | `python3 -m http.server` on `127.0.0.1:8080` serving `RPMS/`; the guest reaches it at `http://10.0.2.2:8080` |
| 6 | `vm-install.sh run --net user --boots 1` with an answers copy that carries the upgrade probe and `expect` 5 |

The probe is the installed-system probe of that install. Its five markers:
1 install v1 from snapshot A; 2 upgrade to v2 from snapshot B; 3 version is 2;
4 `dnf5 upgrade` from the candidate repositories (`RPMS/<arch>` and
`RPMS/noarch`); 5 version is still 2. Snapshot repositories use `gpgcheck=1`
and the shipped release key.

## Evidence

`<evidence>/manifest.json` is the `vm-install.sh` manifest: stage `R2`, role
`qualifier`, the `--odd-task` label, the ISO as input, serial logs as
artifacts, and checks `install-*` and `boot-1-*`. A passing run has
`"result": "pass"`; validate it with `scripts/evidence-manifest.sh validate`.
`fixture-sha256.txt` records the fixture RPM digests.

## Limits

- `verify-repo-signatures.sh` reports signer key IDs; the cryptographic proof
  is the guest's `gpgcheck=1` install of the signed fixtures.
- The drill does not rerun the R2.5 probe set; R2.6 covers it.
- Encrypted answers work because `vm-install.sh` generates the passphrase.

## Prerequisites

`createrepo_c`, `python3`, a mounted build overlay for `mql build`, candidate
repositories indexed under `RPMS/`, and a trusted release key in the ISO
(`maquilinux-release`).
