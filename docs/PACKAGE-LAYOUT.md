# Package layout contract

This document defines the package path contract for the core repository pilot.
It does not change RPM spec semantics, installed package contents or the build
environment.

## Per-package layout

```
packages/<source>/<source>.spec
packages/<source>/sources/<file>
```

- `<source>` is the source package name and matches the spec `Name`.
- The spec file remains the single source of truth for the package definition.
- Local `Source` and `Patch` files live under `packages/<source>/sources/`.
- Package directories contain no build artifacts or generated indexes.
- External and community repositories use the same relative package layout, so
  consumers do not depend on whether a package lives in the core monorepo.

## Legacy compatibility window

The current `SPECS/<source>.spec` and flat `SOURCES/` paths remain readable while
packages migrate. The migration leaves them as compatibility symlinks to the
canonical files in `packages/<source>/`, so existing `mql` commands and tests
continue to work. `internal/pkgfs` accepts these aliases as the package layout
and rejects a source that has two independent spec files, preventing drift.

Shell consumers resolve `packages/<source>/<source>.spec` first and fall back to
`SPECS/` through `lib/common.sh` helpers. Local source lookups check
`packages/<source>/sources/` before `SOURCES/`; new downloads go to the package
directory and add a compatibility symlink under `SOURCES/`.

Migration moves a spec and its local sources together. The resulting RPM must
keep the same files, metadata and dependencies; the compatibility symlinks are
removed only after the inventory and graph checks pass on the package layout.

## Resolver commands

```
maqui-build locate <source> [root]
maqui-build packages [root]
```

Both commands print JSON. `<root>` defaults to the current directory, and
the legacy and package layouts may coexist for different source packages
until the migration is complete.
