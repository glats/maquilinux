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

Name:           harfbuzz
Version:        15.2.0
Release:        1.m264%{?dist}
Summary:        OpenType text shaping engine
License:        MIT
URL:            https://harfbuzz.github.io/
Source0:        https://github.com/harfbuzz/harfbuzz/releases/download/%{version}/harfbuzz-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  freetype-devel
BuildRequires:  glib2-devel
BuildRequires:  cairo-devel
BuildRequires:  icu-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libharfbuzz.so.0()(64bit)
Provides:       libharfbuzz-gobject.so.0()(64bit)
Provides:       libharfbuzz-icu.so.0()(64bit)
Provides:       libharfbuzz-subset.so.0()(64bit)
%endif

%description
HarfBuzz is an OpenType text shaping engine.

%prep
%setup -q -n harfbuzz-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Dgobject=enabled -Dicu=enabled -Dfreetype=enabled -Dcairo=enabled -Dtests=disabled
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Dgobject=enabled -Dicu=enabled -Dfreetype=enabled -Dcairo=enabled -Dtests=disabled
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
Summary:        Development files for harfbuzz
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against harfbuzz.

%files devel
%license COPYING
%{_includedir}/harfbuzz/
%{multilibdir}/libharfbuzz.so
%{multilibdir}/libharfbuzz-gobject.so
%{multilibdir}/libharfbuzz-icu.so
%{multilibdir}/libharfbuzz-subset.so
%{multilibdir}/pkgconfig/harfbuzz.pc
%{multilibdir}/pkgconfig/harfbuzz-gobject.pc
%{multilibdir}/pkgconfig/harfbuzz-icu.pc
%{multilibdir}/pkgconfig/harfbuzz-subset.pc
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libharfbuzz.so.0*
%{multilibdir}/libharfbuzz-gobject.so.0*
%{multilibdir}/libharfbuzz-icu.so.0*
%{multilibdir}/libharfbuzz-subset.so.0*
%{_bindir}/hb-*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 15.2.0-1.m264
- Initial package for Maqui Linux 26.4