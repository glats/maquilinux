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

Name:           fontconfig
Version:        2.15.0
Release:        1.m264%{?dist}
Summary:        Font configuration and customization library
License:        MIT
URL:            https://www.freedesktop.org/wiki/Software/fontconfig/
Source0:        https://www.freedesktop.org/software/fontconfig/release/fontconfig-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  freetype-devel
BuildRequires:  expat-devel
BuildRequires:  gperf
BuildRequires:  python3

%description
Fontconfig is a library designed to provide system-wide font configuration,
customization and application access.

%prep
%setup -q -n fontconfig-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddoc=disabled -Dtests=disabled
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddoc=disabled -Dtests=disabled
%endif
%meson_build

%install
%meson_install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for fontconfig
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against fontconfig.

%files devel
%license COPYING
%{_includedir}/fontconfig/
%{multilibdir}/libfontconfig.so
%{multilibdir}/pkgconfig/fontconfig.pc
%endif

%files
%license COPYING
%doc AUTHORS NEWS README.md
%config(noreplace) %{_sysconfdir}/fonts/conf.d/
%{_bindir}/fc-*
%{multilibdir}/libfontconfig.so.*
%{_datadir}/fontconfig/
%{_datadir}/gettext/its/fontconfig.its
%{_datadir}/gettext/its/fontconfig.loc
%{_datadir}/locale/*/LC_MESSAGES/fontconfig*.mo
%{_datadir}/xml/fontconfig/
%{_sysconfdir}/fonts/

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 2.15.0-1.m264
- Initial package for Maqui Linux 26.4