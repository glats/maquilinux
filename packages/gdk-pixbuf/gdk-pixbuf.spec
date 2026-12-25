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
Release:        2.m264%{?dist}
Summary:        Image loading library for GTK
License:        LGPL-2.1-or-later
URL:            https://wiki.gnome.org/Projects/GdkPixbuf
Source0:        https://download.gnome.org/sources/gdk-pixbuf/2.42/gdk-pixbuf-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  gobject-introspection-devel
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  glib2-devel
BuildRequires:  libpng-devel
BuildRequires:  libjpeg-turbo-devel
BuildRequires:  shared-mime-info

%if "%{_target_cpu}" == "x86_64"
Provides:       libgdk_pixbuf-2.0.so.0()(64bit)
Requires:       shared-mime-info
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
%meson -Ddocs=false -Dtests=false -Dbuiltin_loaders= -Drelocatable=false -Dnative_windows_loaders=false -Dman=false -Dintrospection=enabled
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddocs=false -Dtests=false -Dbuiltin_loaders= -Drelocatable=false -Dnative_windows_loaders=false -Dman=false -Dintrospection=enabled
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
%{_datadir}/gir-1.0/GdkPixbuf-2.0.gir
%{_datadir}/gir-1.0/GdkPixdata-2.0.gir
%{multilibdir}/girepository-1.0/GdkPixbuf-2.0.typelib
%{multilibdir}/girepository-1.0/GdkPixdata-2.0.typelib
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libgdk_pixbuf-2.0.so.0*
%{multilibdir}/gdk-pixbuf-2.0/
%{_bindir}/gdk-pixbuf-*
%{_datadir}/thumbnailers/
%{_datadir}/locale/*/LC_MESSAGES/gdk-pixbuf.mo

%if "%{_target_cpu}" == "x86_64"
%post
%{_bindir}/gdk-pixbuf-query-loaders --update-cache || :

%postun
%{_bindir}/gdk-pixbuf-query-loaders --update-cache || :
%endif

%changelog
* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - 2.42.12-2.m264
- Generate the loaders cache after install; without it GTK cannot load any image and the LightDM greeter aborts.
- Require shared-mime-info.

* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2.42.12-1.m264
- Initial package for Maqui Linux 26.4