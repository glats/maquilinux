%global source0_sha256 3d0de73596e36b2daa7c48d77c4426bb091752856912fba720215f756c560dd0
%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%if "%{_target_cpu}" == "i686"
%global multilibdir /usr/lib/i386-linux-gnu
%global enable_devel 0
%else
%global multilibdir /usr/lib/x86_64-linux-gnu
%global enable_devel 1
%endif

Name:           qt6-svg
Version:        6.8.1
Release:        1.m264%{?dist}
Summary:        Qt 6 SVG module
License:        LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only
URL:            https://www.qt.io/
Source0:        https://download.qt.io/archive/qt/6.8/%{version}/submodules/qtsvg-everywhere-src-%{version}.tar.xz

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  qt6-base-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libQt6Svg.so.6()(64bit)
Provides:       libQt6SvgWidgets.so.6()(64bit)
%endif

%description
Qt 6 SVG module providing SVG rendering support.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n qtsvg-everywhere-src-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%endif

export CXXFLAGS="${CXXFLAGS} -include cstdint"
cmake -B build -G Ninja \
    -DCMAKE_INSTALL_PREFIX=%{_prefix} \
    -DCMAKE_INSTALL_LIBDIR=%{multilibdir} \
    -DCMAKE_BUILD_TYPE=Release \
    -DQT_BUILD_EXAMPLES=OFF \
    -DQT_BUILD_TESTS=OFF

cmake --build build -- %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install build

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
rm -rf %{buildroot}%{_datadir}/qt6
%endif

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/qt6-svg-all.list
find . -type l -printf '/%%P\n' | LC_ALL=C sort | grep -E '^/usr/lib(/[^/]+-linux-gnu)?/lib[^/]*\.so$' > %{_builddir}/qt6-svg-sym.list || :
grep -E '^/usr/include/|/pkgconfig/|/cmake/|/mkspecs/|/metatypes/|/modules/|\.prl$|/qt6/bin/|^/usr/bin/' %{_builddir}/qt6-svg-all.list | cat - %{_builddir}/qt6-svg-sym.list | LC_ALL=C sort -u > %{_builddir}/qt6-svg-devel.list
grep -vxFf %{_builddir}/qt6-svg-devel.list %{_builddir}/qt6-svg-all.list > %{_builddir}/qt6-svg-main.list || :

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for qt6-svg
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against qt6-svg.

%files devel -f %{_builddir}/qt6-svg-devel.list
%license LICENSES/*
%endif

%files -f %{_builddir}/qt6-svg-main.list
%license LICENSES/*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 6.8.1-1.m264
- Initial package for Maqui Linux 26.4