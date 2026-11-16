# Backup Flow
<!-- stability: mostly-stable | last-reviewed: 2026-07-10 -->

## Philosophy

Museum-style storage: never delete, never overwrite. Backups accumulate in hot
storage (recent) and cold storage (archive). Old backups are never removed.

## Lifecycle

```
pre-build backup -> build packages -> post-build (success) backup
                               |
                               +-> restore pre-build if failure
```

### Pre-build

Create a snapshot of the current rootfs before any changes:

```bash
mql backup create pre-build-<tag>
```

Runs automatically in CI before the build loop. The tag identifies the build
session (e.g., date or PR number).

### Post-build (success)

Snapshot the rootfs after a successful build, capturing the new state:

```bash
mql backup create post-build-<tag>
```

### Post-build (failure restore)

If the build fails, restore the pre-build state to leave the chroot clean:

```bash
mql backup restore pre-build-<tag>
```

In CI, this runs via `if: failure()` GitHub Actions conditional.

## Commands

```bash
mql backup create <tag>       # Create backup of current base rootfs
mql backup list               # List all backups
mql backup restore <name>     # Restore from backup
mql backup museum             # View hot + cold storage
```

## Storage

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
