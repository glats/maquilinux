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
URL:            https://www.cairographics.org/
Source0:        https://www.cairographics.org/releases/cairo-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  glib2-devel
BuildRequires:  libpng-devel
BuildRequires:  pixman-devel
BuildRequires:  fontconfig-devel
BuildRequires:  freetype-devel
BuildRequires:  lzo-devel
BuildRequires:  zlib-devel
BuildRequires:  perl
BuildRequires:  python3

%description
Cairo is a 2D graphics library with support for multiple output devices.

%prep
%setup -q -n cairo-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Dgtk_doc=false -Dtests=disabled -Ddwrite=disabled -Dfontconfig=enabled -Dfreetype=enabled -Dpng=enabled -Dxcb=disabled -Dxlib=enabled  -Dglib=enabled
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Dgtk_doc=false -Dtests=disabled -Ddwrite=disabled -Dfontconfig=enabled -Dfreetype=enabled -Dpng=enabled -Dxcb=disabled -Dxlib=enabled  -Dglib=enabled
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
%{multilibdir}/libcairo-script-interpreter.so
%{multilibdir}/cairo/
%{multilibdir}/pkgconfig/cairo*.pc
%endif

%files
%license COPYING
%doc NEWS README.md
%{_bindir}/cairo-trace
%{multilibdir}/libcairo*.so.*

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 1.18.0-1.m264
- Initial package for Maqui Linux 26.4