%if "%{_target_cpu}" == "i686"
%global multilibdir /usr/lib/i386-linux-gnu
%else
%global multilibdir /usr/lib/x86_64-linux-gnu
%endif

Name:           json-glib
Version:        1.10.6
Release:        1.m264%{?dist}
Summary:        JSON parser for GLib-based libraries
License:        LGPL-2.1-or-later
URL:            https://gitlab.gnome.org/GNOME/json-glib
Source0:        https://download.gnome.org/sources/json-glib/1.10/json-glib-%{version}.tar.xz
BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  pkgconfig
BuildRequires:  glib2-devel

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
    -Dman=false \
    -Dtests=false \
    -Dinstalled_tests=false \
    -Ddocumentation=disabled
%meson_build
%install
%meson_install
%files
%license COPYING
%doc README.md
%{multilibdir}/libjson-glib-1.0.so.*
%{_bindir}/json-glib-format
%{_bindir}/json-glib-validate
%{_datadir}/locale/*/LC_MESSAGES/json-glib-1.0.mo
%files devel
%{_includedir}/json-glib-1.0
%{multilibdir}/libjson-glib-1.0.so
%{multilibdir}/pkgconfig/json-glib-1.0.pc
%{_datadir}/gir-1.0/Json-1.0.gir
%{multilibdir}/girepository-1.0/Json-1.0.typelib
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 1.10.4-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}