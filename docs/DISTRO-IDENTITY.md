# Maqui Linux: Distro Identity and Definition

## Scope and status

Maqui Linux is an independent Linux distribution built from source, packaged
with RPM and DNF5, initialized by OpenRC, with x86_64 and i686 multiarch
support.

This document describes what the project is and what it has already
demonstrated. Capabilities that are goals rather than proven results are
marked as goals, and the plan that owns them lives in `odd/roadmap.md`.

Officially supported means RPM and DNF5, OpenRC, glibc and GCC on x86_64 with
i686 compatibility. Forks may add other init systems or architectures, such as
aarch64, but such additions are not supported by the Maqui Linux team.

## What is Maqui Linux

The project was born from the conviction that an independent distribution
should own its entire stack -- from toolchain to package manager -- without
inheriting decisions made by other projects. Maqui originated on a Linux From
Scratch base and has since evolved into a distribution with its own toolchain,
package repository, and build infrastructure.

Rebuilding the distribution from its own repository using its own RPM
specifications is a goal and not a proven capability: a clean, repeatable
bootstrap is still open work in the roadmap (EP01).

## Characteristics

| Characteristic | Detail |
|----------------|--------|
| Package manager | RPM + DNF5 |
| Init system | OpenRC |
| Architectures | x86_64 with i686 multiarch |
| Multiarch layout | `/usr/lib/x86_64-linux-gnu` and `/usr/lib/i386-linux-gnu` |
| C library | glibc |
| Compiler | GCC 15.2.0 (declared in `SPECS/gcc.spec`) |
| Kernel | Linux 6.17.9 (declared in `SPECS/linux.spec`) |
| Release model | Point releases |

The compiler and kernel versions above are the ones declared in `SPECS/`; they
follow the specs and are not frozen for a release.

## Multiarch

Maqui supports both x86_64 and i686 from a single system using a unified
library layout under `/usr/lib`. Both architectures coexist in the same
filesystem: 64-bit libraries live at `/usr/lib/x86_64-linux-gnu` and 32-bit
libraries at `/usr/lib/i386-linux-gnu`. This layout keeps the filesystem
clean and predictable, avoiding separate `/usr/lib64` or `/usr/lib32`
directories. The result is seamless 32-bit compatibility on a 64-bit base,
reproduced across a subset of the packaging specifications in `SPECS/`.

## How Packages Work

Every piece of software in Maqui is defined by an RPM specification file.
These specs are the single source of truth: they encode build configuration,
dependencies, filesystem layout, and distribution policy in one
source-controlled document. No package enters the repository without one.

The repository is regenerated from these specs using `createrepo_c`,
ensuring that every binary RPM traces back to a specific build recipe. This
gives the distribution traceability from each published package to its build
recipe.

## Purpose

Maqui Linux targets developers and Linux enthusiasts who want an
RPM-managed system initialized by OpenRC. Broad hardware coverage, including
proprietary firmware and platforms such as Steam, is a goal and not a proven
capability: support is declared per target only once evidence exists for that
target, as the supported-target contracts in `odd/roadmap.md` require.

## Community

Maqui is built in the open. Development, issue tracking, and contribution
review happen on public infrastructure accessible to anyone. The project
welcomes contributions regardless of background and values direct,
respectful collaboration. Community communication channels are currently
being established and will be announced when available.

## Release and Versioning

Version numbers follow `YY.MM` format. The current release, 26.4,
corresponds to April 2026. Each RPM carries the release tag `1.m264`,
identifying it as part of the Maqui Linux 26.4 package set. The support
window of a release is not defined yet; a release policy is planned work in
the roadmap.

| Component | Detail |
|-----------|--------|
| Version format | YY.MM |
| Current release | 26.4 (April 2026) |
| RPM release tag | `1.m264` |
| Update mechanism | `dnf` against the repository in `SOURCES/maquilinux.repo`; the legacy host keeps serving during the transition to the planned name `repo.maquilinux.org` |

The shipped repository file still points at the legacy host. The move to
`repo.maquilinux.org` for packages and `download.maquilinux.org` for rootfs
and ISO artifacts is planned (roadmap task T17) and is not deployed yet; the
legacy URLs keep serving during the transition window.

## Branding

"Maqui" is the Chilean maqui berry (*Aristotelia chilensis*), a native
South American fruit. The name reflects the distribution's origin and its
independence from established distribution families. The project domain is
`maquilinux.org`; other domains named by older artifacts are not owned by the
team and are not project names.

| Element | Detail |
|---------|--------|
| Name | Maqui Linux |
| Domains | `maquilinux.org` |
