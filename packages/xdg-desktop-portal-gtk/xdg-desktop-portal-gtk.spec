Name:           xdg-desktop-portal-gtk
Version:        1.18.1
Release:        1.m264%{?dist}
Summary:        GTK backend for xdg-desktop-portal
License:        LGPL-2.1-or-later
URL:            https://github.com/flatpak/xdg-desktop-portal-gtk
Source0:        https://github.com/flatpak/xdg-desktop-portal-gtk/releases/download/%{version}/xdg-desktop-portal-gtk-%{version}.tar.xz
BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(glib-2.0)
BuildRequires:  pkgconfig(gio-2.0)
BuildRequires:  pkgconfig(gobject-2.0)
BuildRequires:  pkgconfig(gtk4)
BuildRequires:  pkgconfig(libportal-2)
BuildRequires:  pkgconfig(libadwaita-1)
%description
xdg-desktop-portal-gtk is a GTK backend for xdg-desktop-portal, providing
portal implementations for file chooser, notifications, and other desktop
integrations using GTK dialogs.
%prep
%autosetup -p1
%build
%meson \
    -Dman=true \
    -Ddocumentation=false
%meson_build
%install
%meson_install
%files
%license COPYING
%doc README.md
%{_libexecdir}/xdg-desktop-portal-gtk
%{_datadir}/dbus-1/services/org.freedesktop.portal.Desktop.gtk.service
%{_datadir}/xdg-desktop-portal/portals/gtk.portal
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 1.18.1-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}