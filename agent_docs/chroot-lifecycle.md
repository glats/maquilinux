# Chroot Lifecycle
<!-- stability: mostly-stable | last-reviewed: 2026-07-10 -->

Maqui uses an overlayfs-based chroot. The base rootfs is immutable; all
changes happen in a writable overlay layer. This gives reproducible builds
and safe experimentation.

## Overlay Model

```
$MQL_ROOTFS/
  base/          Immutable rootfs (lower layer)
  layers/
    upper/       Writable changes
    work/        Overlay work directory
  merged/        Active overlay mount
  repo/          Local RPM repository
```

`MQL_ROOTFS` defaults to `/mnt/maquilinux`. Check the effective path with `mql config`.

## Bind Mounts

Inside the chroot, the workspace and RPM repo are bind-mounted:

| Host path | Chroot path |
|-----------|-------------|
| Project root | `/workspace` and `/mnt/workspace` |
| `$MQL_ROOTFS/repo/` | `/mnt/repo` |

Virtual filesystems are automatically mounted: `proc`, `dev`, `dev/pts`,
`dev/shm`, `sys`, `run`.

## Common Operations

```bash
mql chroot                     # Enter overlay chroot shell
mql chroot --exec "<cmd>"      # Run single command in chroot
mql chroot --reset             # Discard all overlay changes
mql chroot --persist <name>    # Save overlay snapshot
mql chroot --promote           # Merge overlay into base (interactive)
```

## Promote Gotcha

Promotion changes the base for every user of this rootfs. Obtain explicit
approval, review the overlay and confirm `mql chroot --promote` interactively.
If confirmation is unavailable, leave the overlay intact for the operator.

## Stale Mount Recovery

Check `mql config` and inspect the mount tree under the selected rootfs's
`merged/` directory with `findmnt`. Confirm ownership and check for active
builds and shells. If the target is shared or busy, coordinate with its owner
before proceeding.

Once idle and explicitly authorized, run `mql chroot --umount` against that
configuration. Inspect the mount tree again. If mounts persist, record their
paths and the error before proposing further recovery.

## Related Docs

- [Build Workflow](build-workflow.md) -- what happens inside the chroot
- [Troubleshooting](troubleshooting.md) -- recovery from mount failures
