# Backup Flow
<!-- stability: mostly-stable | last-reviewed: 2026-07-10 -->

## Philosophy

Never delete or overwrite backups. Use local snapshots to protect the build
base from bad changes and separate archives to protect against disk failure.

## Per-spec build snapshots

Set `MQL_SNAPSHOT_DIR` in the runner's unversioned `mql.local`. It must be an
existing directory outside the base tree, on the same reflink-capable
filesystem as the base. On the build host, run with enough privileges to read
the base and preserve its ownership, extended attributes, and device nodes.

Both `mql build` and the CI RPM job run the same gate on the host for every spec:

1. `mql backup snapshot create pre-<spec>` copies and verifies the base. A failure
   stops the build before it starts.
2. Build the RPMs in the chroot.
3. `mql backup snapshot create post-<spec>` copies and verifies the base again,
   even if the build failed. A post-snapshot failure fails the CI job before
   publication and leaves any built RPMs in place.

Snapshots capture the base only, not the active overlay. They share the base's
disk and do **not** protect against disk failure. Creation never falls back to
a full copy, overwrites a snapshot, or deletes an incomplete one. Failed
copies and verification failures leave a `.partial` directory rather than a
finished snapshot. The build does not automatically restore any backup.

To create a snapshot outside the build gate or recheck a finished snapshot:

```bash
mql backup snapshot create <tag>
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
