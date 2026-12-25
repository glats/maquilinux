%global source0_sha256 cf8666ec0f0a720feab641ea3e195af1406a40080d118d1cf4ffaf123c6fab08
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

Name:           kwidgetsaddons
Version:        6.8.0
Release:        1.m264%{?dist}
Summary:        Additional widgets for KDE Frameworks
License:        LGPL-2.1-or-later
URL:            https://api.kde.org/frameworks/kwidgetsaddons/html/
Source0:        https://download.kde.org/stable/frameworks/6.8/kwidgetsaddons-%{version}.tar.xz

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
KWidgetsAddons provides additional widgets for KDE applications.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n kwidgetsaddons-%{version}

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
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/kwidgetsaddons-all.list
find . -type l -printf '/%%P\n' | LC_ALL=C sort | grep -E '^/usr/lib(/[^/]+-linux-gnu)?/lib[^/]*\.so$' > %{_builddir}/kwidgetsaddons-sym.list || :
grep -E '^/usr/include/|/pkgconfig/|/cmake/|/libexec/kf6/kconfig_compiler' %{_builddir}/kwidgetsaddons-all.list | cat - %{_builddir}/kwidgetsaddons-sym.list | LC_ALL=C sort -u > %{_builddir}/kwidgetsaddons-devel.list
grep -vxFf %{_builddir}/kwidgetsaddons-devel.list %{_builddir}/kwidgetsaddons-all.list > %{_builddir}/kwidgetsaddons-main.list || :

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for kwidgetsaddons
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against kwidgetsaddons.

%files devel -f %{_builddir}/kwidgetsaddons-devel.list
%license LICENSES
%endif

%files -f %{_builddir}/kwidgetsaddons-main.list
%license LICENSES
%doc README.md

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 6.8.0-1.m264
- Initial package for Maqui Linux 26.4