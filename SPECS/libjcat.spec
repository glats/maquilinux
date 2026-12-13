Name:           libjcat
Version:        0.2.2
Release:        1.m264%{?dist}
Summary:        Library for Jcat file format
License:        LGPL-2.1-or-later
URL:            https://github.com/hughsie/libjcat
Source0:        https://github.com/hughsie/libjcat/releases/download/%{version}/libjcat-%{version}.tar.xz
BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(glib-2.0)
BuildRequires:  pkgconfig(gio-2.0)
BuildRequires:  pkgconfig(json-glib-1.0)
BuildRequires:  pkgconfig(libgcrypt)
BuildRequires:  pkgconfig(libxmlb)
%description
libjcat is a library for the Jcat file format, used for storing signed
and compressed firmware metadata.
%package devel
Summary:        Development files for libjcat
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       pkgconfig
%description devel
Development files for libjcat including headers and pkgconfig files.
%prep
%autosetup -p1
%build
%meson \
    -Dgtkdoc=false \
    -Dman=true
%meson_build
%install
%meson_install
%files
%license COPYING
%doc README.md
%{_libdir}/libjcat.so.*
%{_mandir}/man3/jcat-*.3*
%files devel
%{_includedir}/libjcat-*
%{_libdir}/libjcat.so
%{_libdir}/pkgconfig/libjcat.pc
%{_datadir}/gir-1.0/Jcat-*.gir
%{_datadir}/vala/vapi/libjcat.*
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 0.2.2-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}