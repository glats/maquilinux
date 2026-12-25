%global source0_sha256 95d8e2cae530c546d9437459deb8a1bea38d572f0f9772cc2860dc143637f256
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

Name:           polkit-qt-1
Version:        0.201.1
Release:        1.m264%{?dist}
Summary:        Qt bindings for PolicyKit
License:        LGPL-2.1-or-later
URL:            https://api.kde.org/polkit-qt-1/html/
Source0:        https://download.kde.org/stable/polkit-qt-1/polkit-qt-1-%{version}.tar.xz

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  extra-cmake-modules
BuildRequires:  qt6-base-devel
BuildRequires:  polkit-devel

%if "%{_target_cpu}" == "i686"
%global multilibdir /usr/lib/i386-linux-gnu
%global enable_devel 0
%else
%global multilibdir /usr/lib/x86_64-linux-gnu
%global enable_devel 1
%endif

%description
Polkit-Qt-1 provides Qt bindings for PolicyKit.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n polkit-qt-1-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%endif

cmake -B build -G Ninja \
    -DCMAKE_INSTALL_PREFIX=%{_prefix} \
    -DCMAKE_INSTALL_LIBDIR=%{multilibdir} \
    -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_TESTING=OFF \
    -DBUILD_QCH=OFF \
    -DQT_MAJOR_VERSION=6

cmake --build build -- %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install build

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/polkit-qt-1-all.list
find . -type l -printf '/%%P\n' | LC_ALL=C sort | grep -E '^/usr/lib(/[^/]+-linux-gnu)?/lib[^/]*\.so$' > %{_builddir}/polkit-qt-1-sym.list || :
grep -E '^/usr/include/|/pkgconfig/|/cmake/|/libexec/kf6/kconfig_compiler' %{_builddir}/polkit-qt-1-all.list | cat - %{_builddir}/polkit-qt-1-sym.list | LC_ALL=C sort -u > %{_builddir}/polkit-qt-1-devel.list
grep -vxFf %{_builddir}/polkit-qt-1-devel.list %{_builddir}/polkit-qt-1-all.list > %{_builddir}/polkit-qt-1-main.list || :

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for polkit-qt-1
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against polkit-qt-1.

%files devel -f %{_builddir}/polkit-qt-1-devel.list
%license LICENSES
%endif

%files -f %{_builddir}/polkit-qt-1-main.list
%license LICENSES
%doc README

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 0.120.0-1.m264
- Initial package for Maqui Linux 26.4