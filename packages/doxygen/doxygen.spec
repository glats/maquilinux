%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global doxygen_tag 1_18_0

Name:           doxygen
Version:        1.18.0
Release:        1.m264%{?dist}
Summary:        Documentation generator from annotated sources
License:        GPL-2.0-or-later
URL:            https://www.doxygen.nl/
ExclusiveArch:  x86_64
Source0:        https://github.com/doxygen/doxygen/releases/download/Release_%{doxygen_tag}/doxygen-%{version}.src.tar.gz

BuildRequires:  gcc-c++
BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  flex
BuildRequires:  bison
BuildRequires:  python3
BuildRequires:  sqlite-devel

%description
Doxygen generates documentation from annotated C, C++ and other sources. This build has no GUI front end, no libclang and no search tools.

%prep
%setup -q -n doxygen-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
cmake -S . -B build -G Ninja \
    -DCMAKE_INSTALL_PREFIX=%{_prefix} \
    -DCMAKE_BUILD_TYPE=Release \
    -Dbuild_wizard=OFF \
    -Dbuild_doc=OFF \
    -Dbuild_search=OFF \
    -Duse_libclang=OFF \
    -Duse_sys_sqlite3=ON
cmake --build build %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install build
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/doxygen-all.list
test -s %{_builddir}/doxygen-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/doxygen-all.list > %{_builddir}/doxygen-devel.list || :
grep -F -x -v -f %{_builddir}/doxygen-devel.list %{_builddir}/doxygen-all.list > %{_builddir}/doxygen-runtime.list
test -s %{_builddir}/doxygen-runtime.list

%files -f %{_builddir}/doxygen-runtime.list
%license LICENSE
%doc README.md

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.18.0-1.m264
- Initial package for Maqui Linux 26.4
