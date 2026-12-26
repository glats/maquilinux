# Spec Conventions
<!-- stability: stable | last-reviewed: 2026-10-16 -->

All RPM spec files follow these conventions. They are the single source of
truth for package definitions.

## Header Fields

| Field | Convention |
|-------|-----------|
| Release | `1.m264` (m264 = Maqui Linux 26.4) |
| License | As declared by upstream |
| URL | Upstream project URL |
| Source0 | `%{name}-%{version}.tar.xz` (or .gz, .bz2) |

## Required Disables

```spec
%global debug_package %{nil}
```

Debug packages are disabled globally. Do not re-enable.

## Multiarch Macros

Specs that build for both architectures (libraries needed by 32-bit software)
include i686 conditionals; base tools built only for x86_64 do not. The
standard pattern:

```spec
%if "%{_target_cpu}" == "i686"
%global multilibdir /usr/lib/i386-linux-gnu
%global enable_devel 0
%else
%global multilibdir /usr/lib/x86_64-linux-gnu
%global enable_devel 1
%endif
```

## Library Directories

| Arch | Path |
|------|------|
| x86_64 | `/usr/lib/x86_64-linux-gnu` |
| i686 | `/usr/lib/i386-linux-gnu` |

Packages must not install files under `/usr/lib64` or `/usr/lib32` (Debian
Policy 9.1.1). The `filesystem` package keeps `/lib64`, `/usr/lib64`, and
`/usr/lib32` only as compatibility symlinks into the triplet directories,
because the ELF ABI requires the loader at `/lib64/ld-linux-x86-64.so.2`.
`mql lint fhs` enforces this on built RPMs.

## 32-bit Build Pattern

For libraries that support multiarch, build in a separate directory:

```spec
%build
# 64-bit
./configure --libdir=%{multilibdir}
make

# 32-bit (copy tree, build with -m32)
cp -a ../%{name}-%{version} ../%{name}-%{version}-32
pushd ../%{name}-%{version}-32
CC="gcc -m32" CXX="g++ -m32" \
./configure --host=i686-pc-linux-gnu --libdir=/usr/lib/i386-linux-gnu
make
popd
```

## 32-bit Install Stripping

For 32-bit builds, ship only libraries:

```spec
%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_libdir}/pkgconfig
%endif
```

## Architecture Restrictions

Specs that build for i686 should declare the restriction below. It is not yet
enforced and many i686 specs still lack it (`grep -L ExclusiveArch packages/*/*.spec`):

```spec
ExclusiveArch: x86_64 i686
```

## Lint

`mql lint spec` checks the Release tag, the debug package disable, the License
field, and `%changelog`. It runs on every pull request.

`mql lint spec` also rejects raw `rc-update`/`rc-service` calls in scriptlets.
Specs must use the `%maqui_service_enable`, `%maqui_service_disable` and
`%maqui_service_restart` macros instead, so the init system stays swappable.

`mql lint spec` warns (`SPEC-ARCH`) when a spec names an architecture or a
library directory literally: a literal `x86_64`, a literal triplet such as
`x86_64-linux-gnu`, or a literal `lib64` where the macros of the
architecture apply (`%{_arch}`, `%{_target_cpu}`, `%{_libdir}`). A spec that
spells them out builds on the architectures of today only, so a fork that
adds an architecture has to edit it. The names come from the architecture
table of `lib/arch.sh`: a fork row is flagged by its own name, triplet and
library directory. Empty library directories and plain `lib` are skipped;
duplicate patterns are checked only once.

The rule is a warning, not a violation: it never changes the exit status of
`lint spec`, which stays blocking for the violations above. A spec may name
the architectures on purpose in these places, and the rule leaves them alone:

- `ExclusiveArch`, `ExcludeArch` and `BuildArch` lines
- a conditional on the architecture (`%ifarch`, `%ifnarch`, `%elifarch`, or
  a `%if` on `%{_target_cpu}` or `%{_arch}`) and the lines of its block
- comments
- the `%changelog` section

## Related Docs

- [Build Workflow](build-workflow.md) -- the build pipeline
- [Multiarch Guide](multiarch-guide.md) -- detailed multiarch patterns
