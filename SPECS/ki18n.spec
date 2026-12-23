%global source0_sha256 71d73a058e5267897ad3fd820274e4c8ed770e3c2eeeecabc80b9be8d4f2868e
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

Name:           ki18n
Version:        6.8.0
Release:        1.m264%{?dist}
Summary:        Internationalization framework for KDE Frameworks
License:        LGPL-2.1-or-later
URL:            https://api.kde.org/frameworks/ki18n/html/
Source0:        https://download.kde.org/stable/frameworks/6.8/ki18n-%{version}.tar.xz

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  extra-cmake-modules
BuildRequires:  qt6-base-devel
BuildRequires:  qt6-declarative-devel
BuildRequires:  gettext

%if "%{_target_cpu}" == "i686"
%global multilibdir /usr/lib/i386-linux-gnu
%global enable_devel 0
%else
%global multilibdir /usr/lib/x86_64-linux-gnu
%global enable_devel 1
%endif

%description
KI18n provides internationalization support for KDE applications.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n ki18n-%{version}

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
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/ki18n-all.list
find . -type l -printf '/%%P\n' | LC_ALL=C sort | grep -E '^/usr/lib(/[^/]+-linux-gnu)?/lib[^/]*\.so$' > %{_builddir}/ki18n-sym.list || :
grep -E '^/usr/include/|/pkgconfig/|/cmake/|/libexec/kf6/kconfig_compiler' %{_builddir}/ki18n-all.list | cat - %{_builddir}/ki18n-sym.list | LC_ALL=C sort -u > %{_builddir}/ki18n-devel.list
grep -vxFf %{_builddir}/ki18n-devel.list %{_builddir}/ki18n-all.list > %{_builddir}/ki18n-main.list || :

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for ki18n
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against ki18n.

%files devel -f %{_builddir}/ki18n-devel.list
%license LICENSES
%endif

%files -f %{_builddir}/ki18n-main.list
%license LICENSES
%doc README.md

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 6.8.0-1.m264
- Initial package for Maqui Linux 26.4