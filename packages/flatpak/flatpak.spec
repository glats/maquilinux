Name:           flatpak
Version:        1.18.1
Release:        1.m264%{?dist}
Summary:        Application sandboxing and distribution framework
License:        LGPL-2.0-or-later
URL:            https://flatpak.org/
Source0:        https://github.com/flatpak/flatpak/releases/download/%{version}/flatpak-%{version}.tar.xz
BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(glib-2.0)
BuildRequires:  pkgconfig(gio-2.0)
BuildRequires:  pkgconfig(gobject-2.0)
BuildRequires:  pkgconfig(libxml-2.0)
BuildRequires:  pkgconfig(libseccomp)
BuildRequires:  pkgconfig(libcap)
BuildRequires:  pkgconfig(libsystemd)
BuildRequires:  pkgconfig(ostree-1)
BuildRequires:  pkgconfig(appstream)
BuildRequires:  pkgconfig(json-glib-1.0)
BuildRequires:  pkgconfig(fuse3)
BuildRequires:  pkgconfig(polkit-gobject-1)
BuildRequires:  pkgconfig(libostree-1)
BuildRequires:  pkgconfig(libportal-2)
BuildRequires:  python3-devel
BuildRequires:  gettext
BuildRequires:  bison
BuildRequires:  flex
%description
Flatpak is a system for building, distributing, and running sandboxed desktop
applications on Linux. It provides a sandboxed environment where applications
can run isolated from the host system while still being able to access
specific resources through portals.
%package libs
Summary:        Flatpak shared libraries
%description libs
Shared libraries for Flatpak.
%package devel
Summary:        Development files for flatpak
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       pkgconfig
%description devel
Development files for flatpak including headers and pkgconfig files.
%package session-helper
Summary:        Flatpak session helper
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description session-helper
Flatpak session helper for desktop integration.
%prep
%autosetup -p1
%build
%meson \
    -Dsystem_bubblewrap=bwrap \
    -Dsystem_ostree=enabled \
    -Dsystem_appstream=enabled \
    -Dsession_helper=enabled \
    -Ddocumentation=false \
    -Dman=true \
    -Dtests=false
%meson_build
%install
%meson_install
%files
%license COPYING
%doc README.md
%{_bindir}/flatpak
%{_bindir}/flatpak-builder
%{_libdir}/flatpak
%{_libexecdir}/flatpak-*
%{_mandir}/man1/flatpak*.1*
%{_mandir}/man5/flatpak*.5*
%dir %{_sysconfdir}/flatpak
%dir %{_sysconfdir}/flatpak/remotes.d
%dir %{_datadir}/flatpak
%dir %{_datadir}/flatpak/runtime
%dir %{_datadir}/flatpak/app
%dir %{_localstatedir}/lib/flatpak
%dir %{_localstatedir}/lib/flatpak/repo
%dir %{_localstatedir}/lib/flatpak/runtime
%dir %{_localstatedir}/lib/flatpak/app
%files libs
%{_libdir}/libflatpak.so.*
%files devel
%{_includedir}/flatpak
%{_libdir}/libflatpak.so
%{_libdir}/pkgconfig/flatpak.pc
%{_datadir}/gir-1.0/Flatpak-1.0.gir
%files session-helper
%{_libexecdir}/flatpak-session-helper
%{_datadir}/dbus-1/services/org.freedesktop.Flatpak.SessionHelper.service
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 1.18.1-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}