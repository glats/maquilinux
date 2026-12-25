# Maqui Linux

Maqui Linux is an independent Linux distribution built entirely from source.
Every userland package is wrapped
in an RPM spec file, giving us repeatable builds, a consistent filesystem
ownership model, and a place to encode distribution-specific policy. The result
is a 64-bit x86_64 system with i686 multilib support, managed entirely by
RPM + DNF5, and initialized by OpenRC.
Package definitions live in `packages/` with local sources beside each spec;
`SPECS/` and `SOURCES/` remain compatibility symlinks during the migration.

Rebuilding Maqui Linux from its own repository, and producing a bootable live
ISO without relying on any external distribution, is a goal and not a proven
capability yet: a clean, repeatable base build is still open work in the
roadmap (EP01, see `odd/roadmap.md`).

The `mql` CLI is the single entry point for all development tasks — building
packages, managing the overlay chroot, generating ISOs, and publishing to the
production RPM repository at `repo.maquilinux.org`.

Development happens against a dedicated ext4 disk using an overlayfs-based
workflow. The base rootfs is immutable; all changes happen on an overlay layer
that can be reset, snapshotted, or promoted to the new base. The Nix devShell
(`nix develop`) provides all host tools; standalone development on any distro
is equally supported.

---

## Quick Start

New to the project? Start with:

```
docs/GETTING-STARTED.md
```

It covers prerequisites, disk setup, your first build, and the daily workflow
in under an hour.

---

## Dev Workflow (3-liner)

```bash
nix develop                            # Enter dev shell (or install tools manually)
mql build <spec>                       # Build an RPM
mql chroot --exec "dnf install /mnt/repo/<pkg>-*.rpm"  # Install in chroot
```

---

## `mql` CLI Reference

```
mql chroot                       Enter overlay chroot
mql chroot --exec "<cmd>"        Run command in chroot
mql chroot --reset               Discard overlay changes
mql chroot --persist <name>      Save snapshot
mql chroot --promote             Merge overlay into base (interactive confirm required)
mql build <spec>                 Build RPM
mql build <spec> --both          Build 64+32 bit
mql install <spec>               Install RPM in chroot
mql repo update                  Regenerate repo metadata
mql repo sync                    Publish to repo.maquilinux.org
mql release rootfs               Generate rootfs from RPMs
mql release tarball              Package rootfs as .tar.xz
mql release compose <profile>    Compose an image profile in the chroot
mql release iso [profile]        Generate bootable live ISO
mql test vm                      Boot in QEMU
mql test smoke                   Run smoke tests
mql config                       Show active config
```

---

## RPM Versioning Scheme

Every spec in this repository uses a consistent scheme for `Version` and
`Release`.

Example filename: `maquilinux-1-1.m264.noarch.rpm`

| Field | Meaning |
| ----- | ------- |
| `Version: 1` | The upstream software version |
| `Release: 1.m264%{?dist}` | `1` = packaging revision; `m264` = Maqui Linux 26.4 distro tag |

- Bump `Version` when the upstream software version changes.
- Bump the numeric part of `Release` when only the spec or packaging changes.
- Keep the `m264` suffix consistent across all specs.

---

## Multiarch Strategy

Maqui Linux uses a **Debian-like multiarch layout** on an x86_64 system with
optional i686 (32-bit) libraries:

- 64-bit libraries: `/usr/lib/x86_64-linux-gnu`
- 32-bit libraries: `/usr/lib/i386-linux-gnu`
- Do **not** use `/usr/lib64`, `/usr/lib32`, or any x32 paths.

Specs enforce this via `--libdir=...` in `configure` / CMake calls, and via
`%if "%{_target_cpu}" == "i686"` conditionals for packages that carry 32-bit
variants.

Library-heavy packages that need 32-bit compatibility (`glibc`, `zlib`,
`openssl`) are built as a single x86_64 RPM that may contain both 64-bit and
32-bit libraries in the respective multiarch directories.

### Standard 32-bit build pattern

```spec
%prep
%setup -q -n %{name}-%{version}
cp -a . ../%{name}-%{version}-32

%build
# 64-bit
./configure --prefix=%{_prefix} --libdir=/usr/lib/x86_64-linux-gnu
make %{?_smp_mflags}

# 32-bit
pushd ../%{name}-%{version}-32
CC="gcc -m32" CXX="g++ -m32" \
./configure --prefix=%{_prefix} --host=i686-pc-linux-gnu \
            --libdir=/usr/lib/i386-linux-gnu
make %{?_smp_mflags}
popd
```

See `SPECS/SPEC_TEMPLATE.md` for the full Gen3 spec template.

---

## Documentation Index

| Document | Covers |
| -------- | ------ |
| `docs/agents/standalone-developer.md` | **Start here**: tools (Nix or standalone), rootfs download, first chroot |
| `AGENTS.md` | Agent entry point and index of `agent_docs/` |
| `DESIGN.md` | Maqui Uva palette, typography, website, and desktop branding |
| `docs/DISTRO-ARCHITECTURE.md` | Accepted distro platform decisions, package layout, build queue and desktop order |
| `docs/PACKAGE-LAYOUT.md` | Per-package spec and source layout, compatibility symlinks |
| `web/README.md` | Hugo website and Sveltia CMS |
| `agent_docs/build-workflow.md` | Spec to RPM pipeline |
| `agent_docs/spec-conventions.md` | Spec format, release tag, multiarch, lint |
| `agent_docs/chroot-lifecycle.md` | Overlay chroot layers and state |
| `agent_docs/release-engineering.md` | Rootfs and ISO release pipeline |
| `agent_docs/mql-cli-reference.md` | Full `mql` CLI reference |
| `CONTRIBUTING.md` | Contribution workflow |
| `SPECS/SPEC_TEMPLATE.md` | Distro health requirements (REQ-01..16) |
| `docs/PORTING.md` | Fork scope: architecture and init extension points, and what is out of scope |
