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

Name:           desktop-file-utils
Version:        0.28
Release:        1.m264%{?dist}
Summary:        Utilities for manipulating desktop files
License:        GPL-2.0-or-later
URL:            https://www.freedesktop.org/wiki/Software/desktop-file-utils/
Source0:        https://www.freedesktop.org/software/desktop-file-utils/releases/desktop-file-utils-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  glib2-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       desktop-file-utils
%endif

%description
Utilities for manipulating .desktop files.

%prep
%setup -q -n desktop-file-utils-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson
%endif
%meson_build

%install
%meson_install

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%files
%license COPYING
%doc README.md
%{_bindir}/desktop-file-*
%{_datadir}/desktop-file-utils/
%{_mandir}/man1/desktop-file-*.1*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 0.28-1.m264
- Initial package for Maqui Linux 26.4