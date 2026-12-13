# R2 Upgrade Drill

The upgrade drill tests `dnf5 upgrade` across repository snapshots and validates
that the installed system survives a full-system upgrade from the candidate
repository.

## Prerequisites

- A built live ISO (`--iso`)
- An answers directory with `install.conf` (`--answers`)
- The `maqui-upgrade-probe` fixture spec at `tests/fixtures/specs/maqui-upgrade-probe.spec`
- Sources for the probe in `SOURCES/maqui-upgrade-probe-1.tar.gz` and `SOURCES/maqui-upgrade-probe-2.tar.gz`
- RPM signing keys configured (fixtures must be signed)

## Running the Drill

```bash
scripts/vm-upgrade-drill.sh run \
    --iso /path/to/maqui-live.iso \
    --firmware bios \
    --answers tests/fixtures/answers/bios-ext4-plain \
    --evidence evidence/upgrade-drill \
    --arch x86_64
```

### Dry Run

To see the exact commands without executing:

```bash
scripts/vm-upgrade-drill.sh run --dry-run \
    --iso /path/to/maqui-live.iso \
    --firmware bios \
    --answers tests/fixtures/answers/bios-ext4-plain
```

## What the Drill Does

1. **Builds probe v1** into repository snapshot A (`RPMS/upgrade-snapshots/A/`)
2. **Builds probe v2** into repository snapshot B (`RPMS/upgrade-snapshots/B/`)
3. **Checks signatures** on both snapshots using `scripts/verify-repo-signatures.sh`
   - If unsigned, exits with code 3 and instructions to sign
4. **Starts HTTP server** on `127.0.0.1:8080` serving both snapshots
   - Guest accesses snapshots at `http://10.0.2.2:8080/A/` and `http://10.0.2.2:8080/B/`
5. **Generates an upgrade probe** that:
   - Verifies v1 is installed (probe 1)
   - Configures dnf to snapshot B and upgrades `maqui-upgrade-probe` (probe 2)
   - Verifies v2 is installed (probe 3)
   - Configures dnf to candidate repo and runs `dnf5 upgrade -y --refresh` (probe 4)
   - Verifies v2 persists after full upgrade (probe 5)
6. **Runs `vm-install.sh`** with the upgrade probe, installing the ISO
7. **Boots the installed disk** via `--skip-install` to run R2.5 probes
8. **Emits evidence manifest** at `evidence/upgrade-drill/manifest.json` with:
   - Stage: R2
   - Role: qualifier
   - Odd-task: master-plan/R2.7
   - Inputs: ISO, probe scripts
   - Artifacts: serial logs from install and boot phases
   - Checks: qemu-exit, probe-1..5, shutdown

## Expected Evidence

A passing manifest has:
- `"result": "pass"`
- All 5 probes exit 0
- Clean shutdown recorded
- QEMU exit 0

## Signing Fixtures

The script does not sign RPMs. Before running (non-dry-run), sign the fixture
RPMs:

```bash
scripts/batch-sign-rpms.sh RPMS/upgrade-snapshots/A
scripts/batch-sign-rpms.sh RPMS/upgrade-snapshots/B
```

If you run without signing, the script exits with code 3.