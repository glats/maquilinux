Name:           xdg-dbus-proxy
Version:        0.1.6
Release:        1.m264%{?dist}
Summary:        Filtering D-Bus proxy for sandboxed applications
License:        LGPL-2.0-or-later
URL:            https://github.com/flatpak/xdg-dbus-proxy
Source0:        https://github.com/flatpak/xdg-dbus-proxy/releases/download/%{version}/xdg-dbus-proxy-%{version}.tar.xz
BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(glib-2.0)
BuildRequires:  pkgconfig(gio-unix-2.0)
%description
xdg-dbus-proxy is a filtering proxy for D-Bus connections. It is used by
Flatpak and other sandboxing technologies to restrict the D-Bus APIs
available to sandboxed applications.
%prep
%autosetup -p1
%build
%meson
%meson_build
%install
%meson_install
%files
%license COPYING
%doc README.md
%{_bindir}/xdg-dbus-proxy
%{_mandir}/man1/xdg-dbus-proxy.1*
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 0.1.6-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}