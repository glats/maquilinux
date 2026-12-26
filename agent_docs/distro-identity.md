# Distro Identity
<!-- stability: stable | last-reviewed: 2026-11-11 -->

Maqui Linux is an independent Linux distribution built from source, packaged
with RPM and DNF5, initialized by OpenRC, with x86_64 and i686 multiarch
support.

The project originated on a Linux From Scratch base and evolved into a
distribution with its own toolchain, package repository, and build
infrastructure.

Rebuilding the distribution from its own repository using its own RPM
specifications is a goal and not a proven capability: a clean, repeatable
bootstrap is still open work in the roadmap (EP01, see `odd/roadmap.md`).

## Characteristics

| Characteristic | Detail |
|----------------|--------|
| Package manager | RPM + DNF5 |
| Init system | OpenRC |
| Architectures | x86_64 with i686 multiarch |
| Multiarch layout | `/usr/lib/x86_64-linux-gnu` and `/usr/lib/i386-linux-gnu` |
| C library | glibc |
| Compiler | GCC 15.2.0 (declared in `packages/gcc/gcc.spec`) |
| Kernel | Linux 6.17.9 (declared in `packages/linux/linux.spec`) |
| Release model | Point releases |
| Version format | YY.MM (26.4 = April 2026) |
| RPM release tag | `1.m264` on all packages |

The compiler and kernel versions above are the ones declared in `packages/`; they
follow the specs and are not frozen for a release.

## Branding

"Maqui" is the Chilean maqui berry (*Aristotelia chilensis*). The project
domain is `maquilinux.org`; other domains named by older artifacts are not
owned by the team and are not project names.

## Related Docs

- [Build Workflow](build-workflow.md) -- the full build pipeline
- [Spec Conventions](spec-conventions.md) -- how specs are structured
- [Canonical Definition](../docs/DISTRO-IDENTITY.md) -- human reference
