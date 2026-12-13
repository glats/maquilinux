# Backup Flow
<!-- stability: mostly-stable | last-reviewed: 2026-07-10 -->

## Philosophy

Never delete or overwrite backups. Use local reflink snapshots to protect the
writable build layer and the base, and separate archives against disk failure.

## Snapshot gates

Set `MQL_SNAPSHOT_DIR` in the runner's unversioned `mql.local`. It must be an
existing directory outside the source trees and on the same reflink-capable
filesystem. Run on the build host with enough privileges to read the trees and
preserve ownership, extended attributes, and device nodes.

| Operation | Verified snapshot | Failure handling |
|-----------|-------------------|------------------|
| Fresh `mql chroot --mount` | `base`, before mounting the selected rootfs | Stop before mounting if the snapshot fails. If a later bind mount fails, fix the cause and rerun the mount command; existing mounts and files are kept. |
| Each `mql build` spec, including in CI | `layers/upper` before and after the build, even if the build fails | A failed pre-snapshot stops the build; a failed post-snapshot fails the job, blocks publication, and keeps built RPMs. |
| `mql chroot --promote` | `base`, before asking for confirmation | A failed snapshot stops promotion without prompting. |

An already mounted overlay can be resumed without another base snapshot.
Snapshots share the source disk and do **not** protect against disk failure.
Creation never falls back to a full copy, overwrites a snapshot, or deletes an
incomplete one. Failed copies and verification failures leave a `.partial`
directory rather than a finished snapshot. Builds never restore automatically.

To create a snapshot outside the build gate or recheck a finished snapshot:

```bash
mql backup snapshot create <tag>
mql backup snapshot create-upper <tag>
mql backup snapshot verify <name>
```

Use the timestamped directory name printed after creation for `<name>`.

## Archive verification

For archive backups, `mql backup verify <archive>` checks XZ integrity, the
tar entry count, and SHA-256 without modifying any files. Pass an archive path
or its full filename in hot storage. Verification requires a neighboring
`.meta` file with one `entries: <count>` line and a `.sha256` sidecar whose
first field is the archive's SHA-256 digest. Old archives without those records
cannot pass verification.

## Archive storage

| Location | Path | Purpose |
|----------|------|---------|
| Hot | `$HOME/maqui-backups/` | Recent backups |
| Cold | `$HOME/maqui-archive/` | Archived (old) backups |

## Rootfs Publishing

After CI validates a build, rootfs tarballs are promoted to:

| URL | Description |
|-----|-------------|
| `https://download.maquilinux.org/latest/maquilinux-rootfs-latest.tar.xz` | Latest rootfs |
| `https://download.maquilinux.org/history/<name>.tar.xz` | Historical versions |

## Push vs Read Boundary

| Direction | Mechanism | From | To | Who |
|-----------|-----------|------|----|-----|
| Push (internal) | SSH + rsync | the builder runner | the publisher | CI runner |
| Push (internal) | SSH + rsync | the builder runner | the publisher (maquiroot) | CI runner |
| Push (internal) | bind-mount | Host workspace | Chroot /mnt/repo | CI runner |
| Read (public) | HTTPS (nginx) | the publisher | Internet | Developers, DNF5 clients |

The boundary is the publisher's nginx. Everything behind it is internal push.
Everything in front is public HTTPS read. Agents must never propose pushing
directly to a public URL. The publisher host is configured per runner via
`MQL_PUBLISHER_HOST` (or the legacy `MQL_REPO_SYNC_HOST`) in `mql.local`.

## Related Docs

- [Build Workflow](build-workflow.md) -- pipeline that calls backup steps
- [Chroot Lifecycle](chroot-lifecycle.md) -- overlay state management
- [Troubleshooting](troubleshooting.md) -- backup recovery and failure modes
