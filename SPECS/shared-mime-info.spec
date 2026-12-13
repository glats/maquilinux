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

Name:           shared-mime-info
Version:        2.4
Release:        1.m264%{?dist}
Summary:        Freedesktop.org shared MIME info database
License:        GPL-2.0-or-later
URL:            https://freedesktop.org/wiki/Software/shared-mime-info/
Source0:        https://gitlab.freedesktop.org/xdg/shared-mime-info/-/archive/%{version}/shared-mime-info-%{version}.tar.gz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  libxml2-devel
BuildRequires:  glib2-devel
BuildRequires:  itstool

%if "%{_target_cpu}" == "x86_64"
Provides:       libshared-mime-info.so()(64bit)
%endif

%description
Freedesktop.org shared MIME info database.

%prep
%setup -q -n shared-mime-info-%{version}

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
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for shared-mime-info
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against shared-mime-info.

%files devel
%license COPYING
%{_includedir}/shared-mime-info/
%{multilibdir}/libshared-mime-info.so
%{multilibdir}/pkgconfig/shared-mime-info.pc
%endif

%files
%license COPYING
%doc README.md
%{_datadir}/mime/
%{_bindir}/update-mime-database

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2.4-1.m264
- Initial package for Maqui Linux 26.4