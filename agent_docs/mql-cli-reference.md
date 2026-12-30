# mql CLI Reference
<!-- stability: evolvable | last-reviewed: 2026-07-10 | regenerate: `mql --help` -->

Complete `mql` command reference. Regenerated from `mql --help` output when
the CLI changes.

## Chroot Management

```
mql chroot                       Enter overlay chroot as interactive shell
mql chroot --exec "<cmd>"        Run a single command inside the chroot
mql chroot --reset               Discard all overlay changes since last promote
mql chroot --persist <name>      Save current overlay state as named snapshot
mql chroot --promote             Merge overlay changes into immutable base
```

## Build and Install

```
mql build <spec>                 Build RPM from spec file (x86_64)
mql build <spec> --both          Build for x86_64 and i686
mql build <spec> --arch i686     Build for i686 only
mql install <spec>               Install built RPM into chroot via DNF5
```

## Repository

```
mql repo update                  Regenerate DNF repository metadata
mql repo sync                    Sync RPMs to production repo (repo.maquilinux.org)
```

## Release

```
mql release rootfs               Generate rootfs from installed RPMs
mql release tarball              Package rootfs as .tar.xz
mql release compose <profile>    Install images/profiles/<profile>.list into the chroot
mql release iso [profile]        Build the live ISO (default live-console)
```

## Testing

```
mql test vm                      Boot the live ISO in QEMU
mql test smoke                   Run smoke tests against the chroot
```

## Lint

```
mql lint fhs [rpm...]            Check built RPMs against Debian filesystem rules
                                 (default: every RPM under RPMS/); exit 1 on violations
```

Rules (Debian Policy 9.1.1 over FHS 3.0): `FHS-USR-LIB64` no files under
`/usr/lib64`; `FHS-LIB64` only the dynamic linker under `/lib64`;
`FHS-TRIPLET` a package installs only into its own architecture triplet;
`FHS-LIB32` no files under `/lib32` or `/usr/lib32`. `/usr/libexec` is allowed.
Needs `rpm` on PATH (on NixOS: `nix shell nixpkgs#rpm -c ./mql lint fhs`).
Tests: `nix shell nixpkgs#bats -c bats tests/`.

```
mql lint spec [--report] [spec...]
                                 Check specs against spec-conventions.md
                                 (default: packages/*/*.spec)
```

Rules: `SPEC-RELEASE` Release is `N.m<tag>` with optional `%{?dist}`, where the
tag comes from `MQL_RELEASEVER` (26.4 gives `m264`); `SPEC-DEBUG`
`%global` or `%define debug_package %{nil}`; `SPEC-LICENSE` License field;
`SPEC-CHANGELOG` `%changelog` section. Text-only, no rpm needed.

```
mql lint docs [--report] [file...]
                                 Repository paths cited in docs must exist
                                 (default: AGENTS.md, README.md, CONTRIBUTING.md,
                                 agent_docs/, docs/)
```

Rule: `DOC-PATH` a backticked path under `agent_docs/`, `docs/`, `lib/`,
`scripts/`, `packages/`, `tests/`, `odd/`, or `.github/` that does not
exist. Globs and `<placeholders>` are skipped. Blocking in CI.

```
mql lint endpoints [--report] [file...]
                                 Flag machine names and legacy domains in versioned
                                 files (default: git-tracked files minus history dirs)
```

Public names never name machines, so URLs and hosts can change without
editing the repository. Rules: `EP-HOST` mDNS machine names (`*.local`);
`EP-LEGACY` domains listed in `MQL_LINT_LEGACY_DOMAINS` in `mql.conf` (contact
emails are ignored); `EP-PRIVATE` patterns in `MQL_LINT_PRIVATE_PATTERNS`, which
is set only in `mql.local` or a CI variable. `EP-HOST` and `EP-PRIVATE` never
print the matched text because the repository is public. `--report` lists
violations and exits 0.

## CI Jobs

```
mql ci <job> [options]            Run one CI job (see `mql ci --help`)
```

The CI jobs are the commands of the self-hosted workflows. Every job of a
workflow is a thin caller: the checkout, one `mql ci <job>` call and the
allowed GitHub-side glue. The jobs are CI-neutral, so the same command runs by
hand, from a systemd unit, over ssh or in any CI: the inputs arrive as flags
or as `MQL_CI_*` variables, the outputs are written as `key=value` lines to
the file of `--output`, and no variable of a CI vendor is read.

| Job | What it does |
|-----|--------------|
| `build-rpms` | Build RPM candidates and require package acceptance tests; never publish |
| `iso` | Build the bootable live ISO and its checksums |
| `merge-overlay` | Promote the overlay chroot into the base rootfs |
| `publish-iso` | Validate and publish the ISO to the publisher or demo host |
| `publish-rootfs` | Validate and promote a rootfs backup to the publisher |

Common options: `--output <file>` writes the outputs of the step, `--plan`
prints the plan of the job and does nothing.

## Backup

```
mql backup create [tag]          Create full rootfs backup
mql backup snapshot create <tag>        Verify and save the base
mql backup snapshot create-upper <tag>  Verify and save the writable overlay
mql backup snapshot verify <name>       Recheck a saved snapshot
mql backup list                  List all backups with metadata
mql backup restore <name>        Restore rootfs from backup
```

## Configuration

```
mql config                       Show active configuration
```

## Environment

| Variable | Default | Purpose |
|----------|---------|---------|
| `MQL_ROOTFS` | `/mnt/maquilinux` | Override rootfs disk location |
| `MQL_RELEASEVER` | Set in `mql.conf` | Release version (e.g., 26.4) |

## Related Docs

- [Build Workflow](build-workflow.md) -- how these commands fit together
- [Chroot Lifecycle](chroot-lifecycle.md) -- the overlay model behind chroot
