Name:           json-glib
Version:        1.10.4
Release:        1.m264%{?dist}
Summary:        JSON parser for GLib-based libraries
License:        LGPL-2.1-or-later
URL:            https://gitlab.gnome.org/GNOME/json-glib
Source0:        https://download.gnome.org/sources/json-glib/1.10/json-glib-%{version}.tar.xz
BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(glib-2.0)
BuildRequires:  pkgconfig(gio-2.0)
%description
JSON-GLib provides a full-featured JSON parser using GLib and GObject APIs.
It supports serialization and deserialization of GObject instances to and
from JSON data streams.
%package devel
Summary:        Development files for json-glib
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       pkgconfig
%description devel
Development files for json-glib including headers and pkgconfig files.
%prep
%autosetup -p1
%build
%meson \
    -Dintrospection=enabled \
    -Dman=true \
    -Ddocumentation=false
%meson_build
%install
%meson_install
%files
%license COPYING
%doc README.md
%{_libdir}/libjson-glib-1.0.so.*
%{_mandir}/man3/json-*.3*
%files devel
%{_includedir}/json-glib-1.0
%{_libdir}/libjson-glib-1.0.so
%{_libdir}/pkgconfig/json-glib-1.0.pc
%{_datadir}/gir-1.0/Json-1.0.gir
%{_datadir}/gtk-doc/html/json-glib
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 1.10.4-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}