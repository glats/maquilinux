# Troubleshooting
<!-- stability: evolvable | last-reviewed: 2026-07-10 -->

Common failure modes when building packages for Maqui Linux, with diagnostic
and recovery commands. Append new failures as they are discovered.

Start with `mql config`. Confirm the effective `MQL_ROOTFS`, its owner and
any active jobs. Obtain authorization before changing shared state.

## Overlay Not Mounted

**Diagnosis:** Inspect the mount tree under the configured `merged/` path
with `findmnt`. A directory alone does not establish a working overlay.

**Fix:** If authorized, run `mql chroot --mount`, then retry the failed check.

## Sources Not Found

**Diagnosis:** rpmbuild fails with "error: File ... not found".

**Fix:**
```bash
scripts/fetch-spec-sources.sh packages/<package>/<package>.spec
# Or download the tarball manually to packages/<package>/sources/
```

## BuildRequires Unresolved

**Diagnosis:** dnf install fails with "nothing provides ...".

**Fix:** Check dependency order. The dependency must be built and installed
first, and `mql repo update` must have been run. See `dependency-resolution.md`.

## Stale Mounts After Crash

**Diagnosis:** Confirm that mounts under the selected `merged/` path are idle.

**Fix:** Follow [stale mount recovery](chroot-lifecycle.md#stale-mount-recovery)
only after explicit unmount approval.

## Promote Confirmation

**Diagnosis:** `mql chroot --promote` hangs or fails in CI.

**Fix:** Stop the unattended step and preserve the overlay. Ask the authorized
operator to review the target and confirm `mql chroot --promote` interactively.

## GPG Signature Errors

**Diagnosis:** dnf install fails with "GPG check FAILED".

**Fix:** Identify the exact RPM and its source. In the authorized target,
inspect the signature with `rpmkeys --checksig --verbose <rpm>` and compare
the signing key fingerprint with the trusted release record. Report a missing
key, unsigned package or invalid signature separately. Keep verification enabled
and retry only after the trust or artifact issue is resolved.

## Workspace Not Bind-Mounted

**Diagnosis:** `ls /mnt/workspace` inside chroot is empty.

**Fix:** Check the bind source and target under the configured
`$MQL_ROOTFS/merged/mnt/workspace`. If missing, follow the authorized mount
procedure above and verify that the expected project files are visible.

## 32-bit Build Missing

**Diagnosis:** `mql build <spec> --both` only builds x86_64.

**Fix:** The spec may lack i686 conditionals. Check for
`%if "%{_target_cpu}" == "i686"` in the spec file. Alternatively, build
i686 explicitly:
```bash
mql build <spec> --arch i686
```

## Related Docs

- [Chroot Lifecycle](chroot-lifecycle.md) -- mount recovery details
- [Dependency Resolution](dependency-resolution.md) -- build order resolution
- [Build Workflow](build-workflow.md) -- the full pipeline
