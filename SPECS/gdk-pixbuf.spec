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

Name:           gdk-pixbuf
Version:        2.42.12
Release:        1.m264%{?dist}
Summary:        Image loading library for GTK
License:        LGPL-2.1-or-later
URL:            https://wiki.gnome.org/Projects/GdkPixbuf
Source0:        https://download.gnome.org/sources/gdk-pixbuf/2.42/gdk-pixbuf-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  glib2-devel
BuildRequires:  libpng-devel
BuildRequires:  libjpeg-turbo-devel
BuildRequires:  libtiff-devel
BuildRequires:  libwebp-devel
BuildRequires:  shared-mime-info

%if "%{_target_cpu}" == "x86_64"
Provides:       libgdk_pixbuf-2.0.so.0()(64bit)
%endif

%description
GdkPixbuf is an image loading library for GTK.

%prep
%setup -q -n gdk-pixbuf-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddocs=false -Dtests=false -Dbuiltin_loaders=png,jpeg,tiff,webp -Drelocatable=false -Dnative_windows_loaders=false
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddocs=false -Dtests=false -Dbuiltin_loaders=png,jpeg,tiff,webp -Drelocatable=false -Dnative_windows_loaders=false
%endif
%meson_build

%install
%meson_install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
rm -rf %{buildroot}%{_libdir}/gdk-pixbuf-2.0
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for gdk-pixbuf
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against gdk-pixbuf.

%files devel
%license COPYING
%{_includedir}/gdk-pixbuf-2.0/
%{multilibdir}/libgdk_pixbuf-2.0.so
%{multilibdir}/pkgconfig/gdk-pixbuf-2.0.pc
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libgdk_pixbuf-2.0.so.0*
%{_libdir}/gdk-pixbuf-2.0/
%{_bindir}/gdk-pixbuf-*
%{_datadir}/gdk-pixbuf-2.0/

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2.42.12-1.m264
- Initial package for Maqui Linux 26.4