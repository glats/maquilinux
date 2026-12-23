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

Name:           gobject-introspection
Version:        1.84.0
Release:        1.m264%{?dist}
Summary:        GObject Introspection
License:        LGPL-2.1-or-later AND GPL-2.0-or-later
URL:            https://gitlab.gnome.org/GNOME/gobject-introspection
Source0:        https://download.gnome.org/sources/gobject-introspection/1.84/gobject-introspection-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  glib2-devel
BuildRequires:  libffi-devel
BuildRequires:  cairo-devel
BuildRequires:  python3-devel
BuildRequires:  python3-mako
BuildRequires:  python3-markupsafe
BuildRequires:  flex
BuildRequires:  bison
BuildRequires:  gettext

%description
GObject Introspection is a middleware layer between C libraries (using GObject)
and language bindings. The library is used at compile time to scan C code and
generate introspection data, and at runtime to access the introspection
repository.

%prep
%setup -q -n gobject-introspection-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
meson setup build \
    --prefix=/usr \
    --libdir=%{multilibdir} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Dgtk_doc=false \
    -Dcairo=enabled
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
meson setup build \
    --prefix=/usr \
    --libdir=%{multilibdir} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Dgtk_doc=false \
    -Dcairo=enabled
%endif
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for gobject-introspection
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against gobject-introspection.

%files devel
%license COPYING
%{_includedir}/gobject-introspection-1.0/
%{multilibdir}/libgirepository-1.0.so
%{multilibdir}/pkgconfig/gobject-introspection-1.0.pc
%{_datadir}/gir-1.0/GIRepository-2.0.gir
%endif

%files
%license COPYING
%doc NEWS
%{_bindir}/g-ir-*
%{_bindir}/g-ir-annotation-tool
%{_mandir}/man1/g-ir-*.1
%{multilibdir}/libgirepository-1.0.so.*
%{multilibdir}/girepository-1.0/
%{multilibdir}/pkgconfig/gobject-introspection*.pc
%{_datadir}/aclocal/introspection.m4
%{_datadir}/gir-1.0/
%{_datadir}/gobject-introspection-1.0/
%{multilibdir}/gobject-introspection/

%changelog
* Fri Dec 18 2026 Maqui Linux <info@maquilinux.org> - 1.84.0-1.m264
- Update GObject Introspection for Pango GIR generation

* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 1.82.0-1.m264
- Initial package for Maqui Linux 26.4