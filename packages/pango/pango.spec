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

Name:           pango
Version:        1.56.4
Release:        1.m264%{?dist}
Summary:        Library for layout and rendering of text
License:        LGPL-2.1-or-later
URL:            https://www.pango.org/
Source0:        https://download.gnome.org/sources/pango/1.56/pango-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  freetype-devel
BuildRequires:  fontconfig-devel
BuildRequires:  cairo-devel
BuildRequires:  harfbuzz-devel
BuildRequires:  fribidi-devel
BuildRequires:  glib2-devel
BuildRequires:  gobject-introspection-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libpango-1.0.so.0()(64bit)
Provides:       libpangocairo-1.0.so.0()(64bit)
Provides:       libpangoft2-1.0.so.0()(64bit)
%endif

%description
Pango is a library for laying out and rendering of text, with an emphasis on internationalization.

%prep
%setup -q -n pango-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Dintrospection=enabled -Dbuild-testsuite=false -Dbuild-examples=false
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Dintrospection=enabled -Dbuild-testsuite=false -Dbuild-examples=false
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
Summary:        Development files for pango
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against pango.

%files devel
%license COPYING
%{_includedir}/pango-1.0/
%{multilibdir}/libpango-1.0.so
%{multilibdir}/libpangocairo-1.0.so
%{multilibdir}/libpangoft2-1.0.so
%{multilibdir}/pkgconfig/pango.pc
%{multilibdir}/pkgconfig/pangocairo.pc
%{multilibdir}/pkgconfig/pangoft2.pc
%{multilibdir}/pkgconfig/pangofc.pc
%{multilibdir}/pkgconfig/pangoot.pc
%{_datadir}/gir-1.0/Pango-1.0.gir
%{_datadir}/gir-1.0/PangoCairo-1.0.gir
%{_datadir}/gir-1.0/PangoFT2-1.0.gir
%{_datadir}/gir-1.0/PangoFc-1.0.gir
%{_datadir}/gir-1.0/PangoOT-1.0.gir
%{multilibdir}/girepository-1.0/Pango-1.0.typelib
%{multilibdir}/girepository-1.0/PangoCairo-1.0.typelib
%{multilibdir}/girepository-1.0/PangoFT2-1.0.typelib
%{multilibdir}/girepository-1.0/PangoFc-1.0.typelib
%{multilibdir}/girepository-1.0/PangoOT-1.0.typelib
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libpango-1.0.so.0*
%{multilibdir}/libpangocairo-1.0.so.0*
%{multilibdir}/libpangoft2-1.0.so.0*

%{_bindir}/pango-*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.56.4-1.m264
- Initial package for Maqui Linux 26.4