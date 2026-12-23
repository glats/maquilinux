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

Name:           atk
Version:        2.38.0
Release:        1.m264%{?dist}
Summary:        GNOME accessibility toolkit
License:        LGPL-2.1-or-later
URL:            https://gitlab.gnome.org/GNOME/atk
Source0:        https://download.gnome.org/sources/atk/2.38/atk-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  glib2-devel
BuildRequires:  gobject-introspection-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libatk-1.0.so.0()(64bit)
%endif

%description
ATK provides the set of accessibility interfaces for GNOME.

%prep
%setup -q -n atk-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddocs=false -Dintrospection=false
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddocs=false -Dintrospection=true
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
Summary:        Development files for atk
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against atk.

%files devel
%license COPYING
%{_includedir}/atk-1.0/
%{multilibdir}/libatk-1.0.so
%{multilibdir}/pkgconfig/atk.pc
%{_datadir}/gir-1.0/Atk-1.0.gir
%{multilibdir}/girepository-1.0/Atk-1.0.typelib
%endif

%files
%license COPYING
%doc README
%{multilibdir}/libatk-1.0.so.0*
%{_datadir}/locale/*/LC_MESSAGES/atk10.mo
%{_datadir}/gir-1.0/Atk-1.0.gir
%{multilibdir}/girepository-1.0/Atk-1.0.typelib

%changelog
* Fri Dec 18 2026 Maqui Linux <info@maquilinux.org> - 2.38.0-1.m264
- Enable introspection for GTK3 GIR generation

* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 2.38.0-1.m264
- Initial package for Maqui Linux 26.4
