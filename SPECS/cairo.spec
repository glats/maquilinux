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

Name:           cairo
Version:        1.18.0
Release:        1.m264%{?dist}
Summary:        2D graphics library
License:        LGPL-2.1-only OR MPL-1.1
URL:            https://cairographics.org/
Source0:        https://cairographics.org/releases/cairo-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  freetype-devel
BuildRequires:  fontconfig-devel
BuildRequires:  pixman-devel
BuildRequires:  libpng-devel
BuildRequires:  glib2-devel
BuildRequires:  harfbuzz-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libcairo.so.2()(64bit)
Provides:       libcairo-gobject.so.2()(64bit)
%endif

%description
Cairo is a 2D graphics library with support for multiple output devices.

%prep
%setup -q -n cairo-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Dfontconfig=enabled -Dfreetype=enabled -Dpng=enabled -Dtee=enabled -Dgobject=enabled -Dtests=disabled
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Dfontconfig=enabled -Dfreetype=enabled -Dpng=enabled -Dtee=enabled -Dgobject=enabled -Dtests=disabled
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
Summary:        Development files for cairo
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against cairo.

%files devel
%license COPYING
%{_includedir}/cairo/
%{multilibdir}/libcairo.so
%{multilibdir}/libcairo-gobject.so
%{multilibdir}/pkgconfig/cairo.pc
%{multilibdir}/pkgconfig/cairo-gobject.pc
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libcairo.so.2*
%{multilibdir}/libcairo-gobject.so.2*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.18.0-1.m264
- Initial package for Maqui Linux 26.4