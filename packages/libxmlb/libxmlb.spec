Name:           libxmlb
Version:        0.3.19
Release:        1.m264%{?dist}
Summary:        Library for querying compressed XML metadata
License:        LGPL-2.1-or-later
URL:            https://github.com/hughsie/libxmlb
Source0:        https://github.com/hughsie/libxmlb/releases/download/%{version}/libxmlb-%{version}.tar.xz
BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(glib-2.0)
BuildRequires:  pkgconfig(gio-2.0)
BuildRequires:  pkgconfig(libstemmer)
BuildRequires:  pkgconfig(xz)
BuildRequires:  pkgconfig(zstd)
BuildRequires:  pkgconfig(lz4)
BuildRequires:  gperf
%description
libxmlb is a library for querying compressed XML metadata. It is used by
fwupd and other tools to efficiently query large XML metadata files.
%package devel
Summary:        Development files for libxmlb
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       pkgconfig
%description devel
Development files for libxmlb including headers and pkgconfig files.
%prep
%autosetup -p1
%build
%meson \
    -Dstemmer=true \
    -Dgtkdoc=false \
    -Dman=true
%meson_build
%install
%meson_install
%files
%license COPYING
%doc README.md
%{_libdir}/libxmlb.so.*
%{_mandir}/man3/xb-*.3*
%files devel
%{_includedir}/libxmlb-*
%{_libdir}/libxmlb.so
%{_libdir}/pkgconfig/libxmlb.pc
%{_datadir}/gir-1.0/Xb-*.gir
%{_datadir}/vala/vapi/libxmlb.*
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 0.3.19-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}