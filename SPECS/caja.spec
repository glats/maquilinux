%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 e82d6eb22a07bd87d9abe801276ca48ac926bc02ea5005bfd65eb022764f9b2e

Name:           caja
Version:        1.28.1
Release:        1.m264%{?dist}
Summary:        MATE file manager
License:        GPL-2.0-or-later
URL:            https://mate-desktop.org/
ExclusiveArch:  x86_64
Source0:        https://github.com/mate-desktop/caja/releases/download/v%{version}/caja-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  intltool
BuildRequires:  glib2-devel >= 2.50.0
BuildRequires:  gtk3-devel >= 3.22.0
BuildRequires:  pango-devel
BuildRequires:  gdk-pixbuf-devel
BuildRequires:  libnotify-devel
BuildRequires:  libxml2-devel
BuildRequires:  libexif-devel
BuildRequires:  mate-desktop-devel >= 1.27.1
BuildRequires:  libICE-devel
BuildRequires:  libSM-devel
BuildRequires:  libX11-devel
Requires:       mate-desktop
Requires:       gvfs

%description
Caja is the MATE file manager, providing a graphical interface for
browsing and managing files and directories.

%package devel
Summary:        Development files for caja
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers, the pkg-config file and the linker file for building caja
extensions.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n caja-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static --disable-wayland --disable-gtk-doc --disable-introspection
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%post
glib-compile-schemas %{_datadir}/glib-2.0/schemas >/dev/null 2>&1 || :
update-mime-database %{_datadir}/mime >/dev/null 2>&1 || :

%postun
glib-compile-schemas %{_datadir}/glib-2.0/schemas >/dev/null 2>&1 || :
update-mime-database %{_datadir}/mime >/dev/null 2>&1 || :

%files
%license COPYING COPYING.LIB COPYING.EXTENSIONS
%doc README NEWS
%{_bindir}/caja
%{_bindir}/caja-autorun-software
%{_bindir}/caja-connect-server
%{_bindir}/caja-file-management-properties
%{multilibdir}/libcaja-extension.so.1*
%{_datadir}/caja/
%{_datadir}/glib-2.0/schemas/*.gschema.xml
%{_datadir}/dbus-1/services/org.mate.freedesktop.FileManager1.service
%{_datadir}/applications/*.desktop
%{_datadir}/metainfo/caja.appdata.xml
%{_datadir}/pixmaps/caja/
%{_datadir}/mime/
%{_datadir}/icons/hicolor/*/emblems/emblem-note.png
%{_mandir}/man1/caja*.1*
%{_datadir}/locale/*/LC_MESSAGES/caja.mo
%{_datadir}/gtk-doc/html/libcaja-extension/

%files devel
%{_includedir}/caja/
%{multilibdir}/libcaja-extension.so
%{multilibdir}/pkgconfig/libcaja-extension.pc

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.28.1-1.m264
- Initial package for Maqui Linux 26.4
