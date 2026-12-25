%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 fdb051d7a12226a0913223ac0025a4672a2111aa6307f9cbb33e31ed0ec76d15

Name:           mate-panel
Version:        1.28.8
Release:        1.m264%{?dist}
Summary:        MATE desktop panel
License:        GPL-2.0-or-later
URL:            https://mate-desktop.org/
ExclusiveArch:  x86_64
Source0:        https://github.com/mate-desktop/mate-panel/releases/download/v%{version}/mate-panel-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  intltool
BuildRequires:  itstool
BuildRequires:  yelp-tools
BuildRequires:  glib2-devel >= 2.50.0
BuildRequires:  gtk3-devel >= 3.22.0
BuildRequires:  pango-devel >= 1.15.4
BuildRequires:  cairo-devel
BuildRequires:  gdk-pixbuf-devel
BuildRequires:  dconf-devel >= 0.13.4
BuildRequires:  mate-desktop-devel >= 1.28.2
BuildRequires:  mate-menus-devel >= 1.21.0
BuildRequires:  libmateweather-devel
BuildRequires:  libwnck3-devel
BuildRequires:  libICE-devel
BuildRequires:  libSM-devel
BuildRequires:  libX11-devel
BuildRequires:  libXext-devel
BuildRequires:  libXi-devel
BuildRequires:  libXrandr-devel
Requires:       dconf
Requires:       mate-menus

%description
mate-panel provides the MATE desktop panel with the main menu, the
taskbar, the system tray and applet support.

%package devel
Summary:        Development files for mate-panel
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers, the pkg-config file and the linker file for building panel
applets.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n mate-panel-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static --disable-wayland
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%post
glib-compile-schemas %{_datadir}/glib-2.0/schemas >/dev/null 2>&1 || :

%postun
glib-compile-schemas %{_datadir}/glib-2.0/schemas >/dev/null 2>&1 || :

%files
%license COPYING
%doc README NEWS
%{_bindir}/mate-panel
%{_bindir}/mate-desktop-item-edit
%{_bindir}/mate-panel-test-applets
%{_libexecdir}/*-applet
%{multilibdir}/libmate-panel-applet-4.so.1*
%{_datadir}/mate-panel/
%{_datadir}/glib-2.0/schemas/*.xml
%{_datadir}/gtk-doc/html/mate-panel-applet/
%{_datadir}/dbus-1/services/*.service
%{_datadir}/applications/mate-panel.desktop
%{_datadir}/icons/hicolor/*/apps/mate-panel*.png
%{_datadir}/icons/hicolor/*/apps/mate-panel*.svg
%{_datadir}/icons/hicolor/scalable/apps/mate-panel*.svg
%{_datadir}/help/*/mate-*/
%{multilibdir}/girepository-1.0/MatePanelApplet-4.0.typelib
%{_mandir}/man1/mate*.1*
%{_datadir}/locale/*/LC_MESSAGES/mate-panel.mo

%files devel
%{_includedir}/mate-panel-4.0/
%{multilibdir}/libmate-panel-applet-4.so
%{multilibdir}/pkgconfig/libmatepanelapplet-4.0.pc
%{_datadir}/gir-1.0/MatePanelApplet-4.0.gir

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.28.8-1.m264
- Initial package for Maqui Linux 26.4
