# Porting Maqui Linux

This document describes what a fork of Maqui Linux may change, where the
extension points are in the tree today, and what the Maqui Linux team does
not support. It is written for a fork that wants another init system (for
example systemd) or another CPU architecture (for example aarch64) without
rewriting the distribution from scratch.

It describes the repository as it stands, not as it might become. Every path
named in backticks exists: `mql lint docs` enforces that, and
`tests/porting-doc.bats` checks that this document keeps naming the
extension points it promises.

## Official scope and fork scope

`docs/DISTRO-IDENTITY.md` is the canonical statement of what the project
supports:

> Officially supported means RPM and DNF5, OpenRC, glibc and GCC on x86_64
> with i686 compatibility. Forks may add other init systems or architectures,
> such as aarch64, but such additions are not supported by the Maqui Linux
> team.

That statement splits in two:

| Dimension | Official (the team builds, tests and ships it) | Fork scope (your work) |
|-----------|--------------------------------------------------|------------------------|
| Package manager | RPM + DNF5 | RPM + DNF5 only |
| Init system | OpenRC | Another init system is allowed |
| C library | glibc | glibc only |
| Compiler | GCC | GCC only |
| Architectures | x86_64 with i686 multilib | Another architecture is allowed |
| Release scheme | `YY.MM`, RPM tag `1.m<YY><M>` | Keep it or define your own |
| Repository layout | `<YY.MM>/<basearch>/stable` | Same shape, one directory per architecture |

The team does not build, test, sign, publish or ship a fork's init system or
architecture. Support for a target is declared in `odd/roadmap.md` only when
evidence exists for it; a fork's own targets carry no such evidence and no
such claim.

## Architecture extension points

### The architecture table

`lib/arch.sh` is the single place where the tree stores an architecture fact.
It is pure data: one row per architecture, pipe-separated fields.

```
<arch>|<triplet>|<multilib partner>|<repo dir>|<qemu system>|<firmware>|<lib dir>|<loader>
```

The two official rows are x86_64 (with i686 as its multilib partner) and i686.
i686 is the 32-bit compatibility side of x86_64, not a separate edition: it
keeps the repository directory `i686` even though its GNU triplet is the i386
one.

Every getter reads from that table, so one row is all that is needed to
teach the tree a new architecture:

| Getter | Answers |
|--------|---------|
| `arch_list` | the architectures, one per line, in table order |
| `arch_is_known` | is this architecture in the table |
| `arch_canonical` | the canonical name (i386 is an accepted spelling of i686) |
| `arch_triplet` | the GNU triplet |
| `arch_multilib_partner` | the multilib partner, empty when there is none |
| `arch_repo_dir` | the repository directory |
| `arch_qemu_system` | the QEMU system emulator binary |
| `arch_firmware` | the space-separated firmware types |
| `arch_lib_dir` | the library directory relative to `/usr` |
| `arch_loader` | the path of the dynamic linker |
| `arch_multilib_lib_dir` | the legacy library directory of a size (`lib64`, `lib32`) |

A fork adds a row in one of two ways:

- Edit the `MQL_ARCH_ROWS` array in `lib/arch.sh`.
- Leave the file alone and export `MQL_ARCH_EXTRA_ROWS`, one row per line in
  the same format. The extra rows are appended after the official ones, so
  the official order is preserved and the fork architecture is listed last.

The non-blocking `SPEC-ARCH` warning follows each added row's name, triplet and library directory; see `agent_docs/spec-conventions.md`.

### The consumers of the table

| Consumer | What it takes from the table |
|----------|-------------------------------|
| `lib/build.sh` | the default build target when a spec names none, and the architectures the `--arch` help lists |
| `lib/repo.sh` | the repository directory of each architecture (`RPMS/<repo dir>`) |
| `lib/vm.sh` | the QEMU system binary of the target architecture |
| `scripts/vm-probe.sh` | the emulator binary of the probed architecture |
| `lib/lint.sh` | the library directories, the dynamic loader and the foreign triplets of the filesystem rules |
| `lib/audit.sh` | the architecture names an RPM file name may end with, and the primary repository directory |
| `scripts/acceptance-test.sh` | the library directory and the triplet of the target architecture, in the multiarch check |

The filesystem rules of `mql lint fhs` are the clearest example: `FHS-USR-LIB64`,
`FHS-LIB64`, `FHS-TRIPLET` and `FHS-LIB32` are computed from the table, so a
row added by a fork gets its own rules without a change in `lib/lint.sh`.

The firmware and multilib-partner columns are not read by any script today:
the getters `arch_firmware` and `arch_multilib_partner` are covered by
`tests/arch.bats` only. They record facts the release tooling will need, and
a fork that wires them into a script is free to do so.

### Architecture macros in the specs

`agent_docs/spec-conventions.md` is the reference for the architecture macros
a spec may use:

- `%{_target_cpu}` in `%if` conditionals for the 32-bit side. As of this
  commit 51 of the 132 specs in `SPECS/` use it; recount with
  `grep -l '%{_target_cpu}' SPECS/*.spec`.
- `%{_libdir}` for the packages that follow the Fedora-style layout. Six
  specs use it.
- `%{_arch}` is available but no spec in `SPECS/` uses it today.

The library directories in the specs are triplet paths
(`/usr/lib/x86_64-linux-gnu`, `/usr/lib/i386-linux-gnu`), never `/usr/lib64`
or `/usr/lib32`; `mql lint fhs` enforces that on built packages.

### The repository layout

The published repository is `<YY.MM>/<basearch>/stable`: the release version
(`MQL_RELEASEVER` in `mql.conf`), the base architecture, and the channel.
`SOURCES/maquilinux.repo` is the file DNF5 reads, and `lib/audit.sh`
resolves the same path on the publisher, using the repository directory of
the first architecture of the table.

### Steps to add an architecture

1. **Add the row.** Edit `lib/arch.sh` or export `MQL_ARCH_EXTRA_ROWS` with
   the triplet, the multilib partner, the repository directory, the QEMU
   system binary, the firmware types, the library directory and the dynamic
   linker of the new architecture.
2. **Provide a native builder.** Packages are compiled inside the overlay
   chroot by `scripts/build-spec.sh`, with the toolchain of that chroot, and
   the `--arch` value is handed to `rpmbuild --target`. The tree ships no
   cross toolchain, so a new architecture needs a rootfs of that
   architecture and a builder that runs it. The `linux/arm64` target in
   `docs/go-builder.md` is a target for the future Go *builder binary*, not
   a way of cross-compiling Maqui Linux packages.
3. **Provide the emulator and the firmware.** The QEMU binary named in the
   row must exist on the machine that runs `mql test vm` and
   `scripts/vm-probe.sh`, and the firmware types named in the row must match
   the images the release tooling builds.
4. **Fix the architecture assumptions of the specs the fork needs.** The
   `%{_target_cpu}` conditionals and the triplet library directories of
   `agent_docs/spec-conventions.md` are x86-specific, and the `ExclusiveArch`
   restriction is not enforced by any lint (see Known hard-coded values).
5. **Publish the new repository directory.** `mql repo update` regenerates
   the metadata of every architecture of the table, so the new directory
   appears with the others.

## Init system extension points

### The service macros

`SOURCES/macros.maquilinux-service` is the only file in the tree that knows
the init system is OpenRC. It defines three RPM scriptlet macros:

| Macro | Used in | Effect |
|-------|---------|--------|
| `%maqui_service_enable` | `%post` | enables the service at a runlevel on first install |
| `%maqui_service_disable` | `%preun` | stops the service and removes it from the runlevel on final erase |
| `%maqui_service_restart` | `%postun` | restarts the service on upgrade, if it is running |

`SPECS/maquilinux-macros.spec` packages the file as
`%{_rpmconfigdir}/macros.d/macros.maquilinux-service`, so every spec of the
distribution can call the macros without depending on OpenRC itself. Each
expansion is guarded by `command -v` and ends in `|| :`, so a macro is a
no-op when the init tools are absent and can never fail an RPM transaction.

### The SPEC-SERVICE lint rule

`mql lint spec` rejects a raw `rc-update` or `rc-service` call inside a
scriptlet: a spec that calls the OpenRC tools directly locks the distribution
to one init system. The rule is `SPEC-SERVICE` in `lib/lint.sh`, and it
applies to `%pre`, `%post`, `%preun`, `%postun`, `%pretrans`, `%posttrans`,
`%verifyscript` and the trigger scriptlets. Text outside a scriptlet is
left alone.

### The image service lists

The image tooling (the rootfs tarball and the live ISO) does not use the
macros: it composes the rootfs directly, so it needs a declarative list of
the services an image starts.

- `images/services/openrc.list` declares the list: one `<runlevel>
  <service>` pair per line.
- `lib/image-services.sh` reads it with `image_services_entries` and applies
  it to a rootfs with `image_services_apply`, dispatching to the backend
  `image_services_apply_<init>`; `image_services_verify` and
  `image_services_verify_<init>` check the result.
- `lib/iso.sh` applies the list to the rootfs it builds with the generic
  `image_services_apply`, and `scripts/provision-rootfs.sh` verifies it
  inside the chroot. The verification calls the OpenRC backend
  `image_services_verify_openrc` directly, so a fork changes that call too.
- `MQL_INIT` in `mql.conf` selects the init system the tooling targets.

`docs/image-services.md` describes the format and the application points in
detail.

### Steps to add another init system

1. **Write another macro backend.** A file in the same format as
   `SOURCES/macros.maquilinux-service`, shipping the same three macro names
   with the same arguments, calling the new init system instead of
   `rc-update` and `rc-service`. Keep the `command -v` guard and the `|| :`
   ending, so the macros stay harmless when the init tools are absent.
2. **Point the macros package at it.** `SPECS/maquilinux-macros.spec` names
   the file in `Source0` and installs it under `%{_rpmconfigdir}/macros.d/`.
3. **Add the service list.** `images/services/<init>.list`, in the format of
   `images/services/openrc.list`.
4. **Add the backends.** `image_services_apply_<init>` and
   `image_services_verify_<init>` in `lib/image-services.sh`, implementing
   the link layout of the new init system.
5. **Select it.** Set `MQL_INIT=<init>` in `mql.conf`.
6. **Add the init-specific package.** The specs ship the init system itself
   (for OpenRC, `SPECS/openrc.spec`); a fork adds its own and keeps the
   service files the new init needs in the specs that own them.

## Unsupported and out of scope

The team does not support, build, test or ship:

- **Another libc.** The tree is glibc: the specs, the multilib layout and
  the dynamic linker paths assume it.
- **Cross-compiling the distribution.** There is no cross toolchain in the
  tree and the build runs natively inside the chroot.
  `docs/go-builder.md` cross-compiles the future Go builder binary for
  `linux/arm64`; that is a target for the tool, not for the packages.
- **Another packaging format.** `SPECS/` is the single source of truth of
  the packages and DNF5 is the installer. A fork that wants another format
  is building another distribution, not porting this one.
- **Another init system or architecture.** A fork may add them, and the
  extension points above exist so it can; the team does not carry them.
- **The legacy library directories.** `/usr/lib64` and `/usr/lib32` stay
  out: `mql lint fhs` rejects them on built packages.
- **Rebuilding the distribution from its own repository as a proven
  capability.** It is a goal, not a proven result (`docs/DISTRO-IDENTITY.md`,
  `odd/roadmap.md`).

## Known hard-coded values

What a fork still has to fix by hand. The list is honest: these are the
places where the tree still names an architecture or an init system
literally.

1. **No architecture rule in `mql lint spec`.** The lint knows
   `SPEC-RELEASE`, `SPEC-DEBUG`, `SPEC-LICENSE`, `SPEC-CHANGELOG` and
   `SPEC-SERVICE` only. The `ExclusiveArch` restriction of
   `agent_docs/spec-conventions.md` is documented but not enforced, and most
   of the specs in `SPECS/` carry no `ExclusiveArch` line: 118 of the 132
   as of this commit, recomputable with
   `grep -L ExclusiveArch SPECS/*.spec`.
2. **`scripts/build-spec.sh` names x86_64 and i686.** The RPM tree it
   creates, the default build it runs and the i686 detection it uses are all
   literal.
3. **`scripts/build-chain.sh` iterates `x86_64 i686`** instead of reading
   the table.
4. **`scripts/install-spec.sh` names x86_64 and i686** and sets the loader
   path of the x86_64 triplet literally.
5. **`scripts/batch-sign-rpms.sh` and `scripts/async-build.sh` default to
   x86_64**, and `scripts/check-build-status.sh` looks for the packages
   under `RPMS/x86_64`.
6. **`lib/iso.sh` installs `/mnt/repo/x86_64/*.rpm`** literally, so the
   rootfs of a fork architecture needs that line changed.
7. **`lib/common.sh` checks for `qemu-system-x86_64`** literally, although
   `lib/vm.sh` and `scripts/vm-probe.sh` take the emulator from the table.
8. **`mql` checks `RPMS/x86_64/repodata/repomd.xml`** literally for the
   repository status.
9. **`lib/audit.sh` names the x86_64 production path in a comment.** The
   code itself uses `audit_primary_repo_dir`, which follows the table.
10. **The `SPEC-SERVICE` rule knows only `rc-update` and `rc-service`.** A
    fork that uses another init system can call its own commands in a
    scriptlet without the lint noticing.

## Related docs

- `docs/DISTRO-IDENTITY.md` -- what the project supports, and the release scheme
- `agent_docs/spec-conventions.md` -- the spec conventions, the architecture macros and the lints
- `agent_docs/multiarch-guide.md` -- the 32-bit patterns in detail
- `docs/image-services.md` -- the image boot service lists
- `docs/go-builder.md` -- the proposal for the Go builder binary
- `odd/roadmap.md` -- the roadmap, and the supported-target contracts
