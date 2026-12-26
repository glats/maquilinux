# Package layout contract

Use one directory per source package in the core repository.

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

## Resolving inputs

Use the helpers in `lib/common.sh` for shell scripts and `internal/pkgfs` for Go.
Resolve specs by source package name and look up each local input relative to
that package. Different packages can supply files with the same basename.

To fetch the sources for a package, run:

```sh
scripts/fetch-spec-sources.sh packages/bash/bash.spec
```

Place downloads in the package's `sources/` directory. The top-level `SOURCES/`
directory is a legacy cache. The conventional directories inside an RPM build
tree are separate from the repository layout.

## Resolver commands

```
maqui-build locate <source> [root]
maqui-build packages [root]
```

Both commands print JSON. `<root>` defaults to the current directory.
