Name:           appstream
Version:        1.0.5
Release:        1.m264%{?dist}
Summary:        Cross-distribution metadata for software components
License:        LGPL-2.1-or-later
URL:            https://www.freedesktop.org/software/appstream/
Source0:        https://www.freedesktop.org/software/appstream/releases/AppStream-%{version}.tar.xz
BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(glib-2.0)
BuildRequires:  pkgconfig(gio-2.0)
BuildRequires:  pkgconfig(libxml-2.0)
BuildRequires:  pkgconfig(libyaml)
BuildRequires:  pkgconfig(libstemmer)
BuildRequires:  pkgconfig(libcurl)
BuildRequires:  pkgconfig(libarchive)
BuildRequires:  pkgconfig(Qt6Core)
BuildRequires:  pkgconfig(Qt6Xml)
BuildRequires:  pkgconfig(Qt6Network)
BuildRequires:  pkgconfig(Qt6DBus)
BuildRequires:  pkgconfig(libxslt)
BuildRequires:  pkgconfig(gio-unix-2.0)
BuildRequires:  pkgconfig(libsystemd)
BuildRequires:  python3-devel
BuildRequires:  gperf
%description
AppStream provides a cross-distribution metadata format for software components.
It includes tools for generating, validating, and converting metadata, as well
as a library for applications to query the metadata.
%package libs
Summary:        AppStream shared libraries
%description libs
Shared libraries for AppStream.
%package devel
Summary:        Development files for appstream
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       pkgconfig
%description devel
Development files for appstream including headers and pkgconfig files.
%package qt6
Summary:        Qt6 bindings for appstream
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       pkgconfig(Qt6Core)
Requires:       pkgconfig(Qt6Xml)
Requires:       pkgconfig(Qt6Network)
Requires:       pkgconfig(Qt6DBus)
%description qt6
Qt6 bindings for AppStream library.
%prep
%autosetup -p1 -n AppStream-%{version}
%build
%meson \
    -Dqt=true \
    -Dqt6=true \
    -Dqt5=false \
    -Dstemmer=true \
    -Drpm=true \
    -Dcompose=true \
    -Dman=true \
    -Ddocumentation=false
%meson_build
%install
%meson_install
%files
%license COPYING
%doc README.md
%{_bindir}/appstreamcli
%{_bindir}/appstream-compose
%{_libdir}/libappstream.so.*
%{_libdir}/libappstream-compose.so.*
%{_mandir}/man1/appstreamcli.1*
%{_mandir}/man1/appstream-compose.1*
%{_mandir}/man8/appstream*.8*
%{_datadir}/appstream
%dir %{_datadir}/appstream/metainfo
%files libs
%{_libdir}/libappstream.so.*
%{_libdir}/libappstream-compose.so.*
%files devel
%{_includedir}/appstream.h
%{_includedir}/appstream-compose.h
%{_libdir}/libappstream.so
%{_libdir}/libappstream-compose.so
%{_libdir}/pkgconfig/appstream.pc
%{_libdir}/pkgconfig/appstream-compose.pc
%files qt6
%{_libdir}/libappstreamqt6.so.*
%{_libdir}/pkgconfig/appstreamqt6.pc
%{_includedir}/appstreamqt6.h
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 1.0.5-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}