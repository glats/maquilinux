%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 b69943fcad6fb05e66681db36f1627ee0a8ccd3bf15c77c52308948f226d6ec8

Name:           engrampa
Version:        1.28.7
Release:        2.m264%{?dist}
Summary:        MATE archive manager
License:        GPL-2.0-or-later
URL:            https://mate-desktop.org/
ExclusiveArch:  x86_64
Source0:        https://github.com/mate-desktop/engrampa/releases/download/v%{version}/engrampa-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  intltool
BuildRequires:  itstool
BuildRequires:  yelp-tools
BuildRequires:  glib2-devel >= 2.50.0
BuildRequires:  gtk3-devel >= 3.22.0
BuildRequires:  json-glib-devel >= 0.14.0
BuildRequires:  libICE-devel
BuildRequires:  libSM-devel
BuildRequires:  caja-devel >= 1.17.1
Requires:       caja
Requires:       file
Requires:       cpio
Requires:       unzip

%description
engrampa is the MATE archive manager, supporting creation and extraction
of archives through the command line archive utilities.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n engrampa-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static --enable-caja-actions --disable-magic
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%post
update-desktop-database -q %{_datadir}/applications >/dev/null 2>&1 || :

%postun
update-desktop-database -q %{_datadir}/applications >/dev/null 2>&1 || :

%files
%license COPYING
%doc README NEWS
%{_bindir}/engrampa
%{_libexecdir}/engrampa
%{_libexecdir}/engrampa-server
%{multilibdir}/caja/extensions-2.0/libcaja-engrampa.so
%{multilibdir}/caja/extensions-2.0/libcaja-engrampa.la
%{_datadir}/caja/extensions/libcaja-engrampa.caja-extension
%{_datadir}/dbus-1/services/org.mate.Engrampa.service
%{_datadir}/glib-2.0/schemas/org.mate.engrampa.gschema.xml
%{_datadir}/engrampa/
%{_datadir}/applications/engrampa.desktop
%{_datadir}/icons/hicolor/*/*/*.png
%{_datadir}/icons/hicolor/scalable/apps/engrampa.svg
%{_datadir}/metainfo/engrampa.appdata.xml
%{_datadir}/help/*/engrampa/
%{_mandir}/man1/engrampa.1*
%{_datadir}/locale/*/LC_MESSAGES/engrampa.mo

%changelog
* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 1.28.7-2.m264
- Match the files upstream actually installs: the caja extension lives under
  extensions-2.0, engrampa-server is a separate helper, and no mime XML ships.

* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.28.7-1.m264
- Initial package for Maqui Linux 26.4
