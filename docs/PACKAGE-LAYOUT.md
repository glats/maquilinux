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
packages migrate. `internal/pkgfs` resolves both layouts and rejects a source
that exists in both, preventing drift between duplicate specs.

Migration moves a spec and its local sources together. The resulting RPM must
keep the same files, metadata and dependencies; the flat paths are removed only
after the inventory and graph checks pass on the package layout.

## Resolver commands

```
maqui-build locate <source> [root]
maqui-build packages [root]
```

Both commands print JSON. `<root>` defaults to the current directory, and
the legacy and package layouts may coexist for different source packages
until the migration is complete.
