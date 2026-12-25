%global source0_sha256 28977f478be5d7d5f5650876bf7b806674ed6fc609d703eea329a819fa4ad99c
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

Name:           kcoreaddons
Version:        6.8.0
Release:        1.m264%{?dist}
Summary:        Core addons for KDE Frameworks
License:        LGPL-2.1-or-later
URL:            https://api.kde.org/frameworks/kcoreaddons/html/
Source0:        https://download.kde.org/stable/frameworks/6.8/kcoreaddons-%{version}.tar.xz

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  extra-cmake-modules
BuildRequires:  qt6-base-devel
BuildRequires:  qt6-declarative-devel
BuildRequires:  kconfig-devel
BuildRequires:  ki18n-devel

%if "%{_target_cpu}" == "i686"
%global multilibdir /usr/lib/i386-linux-gnu
%global enable_devel 0
%else
%global multilibdir /usr/lib/x86_64-linux-gnu
%global enable_devel 1
%endif

%description
KCoreAddons provides core functionality for KDE applications.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n kcoreaddons-%{version}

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
    -DBUILD_QCH=OFF

cmake --build build -- %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install build

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/kcoreaddons-all.list
find . -type l -printf '/%%P\n' | LC_ALL=C sort | grep -E '^/usr/lib(/[^/]+-linux-gnu)?/lib[^/]*\.so$' > %{_builddir}/kcoreaddons-sym.list || :
grep -E '^/usr/include/|/pkgconfig/|/cmake/|/libexec/kf6/kconfig_compiler' %{_builddir}/kcoreaddons-all.list | cat - %{_builddir}/kcoreaddons-sym.list | LC_ALL=C sort -u > %{_builddir}/kcoreaddons-devel.list
grep -vxFf %{_builddir}/kcoreaddons-devel.list %{_builddir}/kcoreaddons-all.list > %{_builddir}/kcoreaddons-main.list || :

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for kcoreaddons
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against kcoreaddons.

%files devel -f %{_builddir}/kcoreaddons-devel.list
%license LICENSES
%endif

%files -f %{_builddir}/kcoreaddons-main.list
%license LICENSES
%doc README.md

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 6.8.0-1.m264
- Initial package for Maqui Linux 26.4