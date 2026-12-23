%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 9c7d4f884fc21342814a186020e04aa1a5d436e9a13ea128d132e232d04b07e4

Name:           mate-terminal
Version:        1.28.3
Release:        1.m264%{?dist}
Summary:        MATE terminal emulator
License:        GPL-3.0-or-later
URL:            https://mate-desktop.org/
ExclusiveArch:  x86_64
Source0:        https://github.com/mate-desktop/mate-terminal/releases/download/v%{version}/mate-terminal-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  intltool
BuildRequires:  itstool
BuildRequires:  yelp-tools
BuildRequires:  glib2-devel >= 2.50.0
BuildRequires:  gtk3-devel >= 3.22.0
BuildRequires:  vte291-devel >= 0.49.1
BuildRequires:  dconf-devel >= 0.13.4
BuildRequires:  libICE-devel
BuildRequires:  libSM-devel
BuildRequires:  libX11-devel
Requires:       dconf
Requires:       mate-desktop

%description
mate-terminal is the MATE terminal emulator, based on the VTE widget
library and supporting multiple profiles and tabs.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n mate-terminal-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static --enable-smclient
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
%{_bindir}/mate-terminal
%{_bindir}/mate-terminal.wrapper
%{_datadir}/applications/mate-terminal.desktop
%{_datadir}/metainfo/mate-terminal.appdata.xml
%{_datadir}/glib-2.0/schemas/org.mate.terminal.gschema.xml
%{_datadir}/help/*/mate-terminal/
%{_mandir}/man1/mate-terminal.1*
%{_datadir}/locale/*/LC_MESSAGES/mate-terminal.mo

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.28.3-1.m264
- Initial package for Maqui Linux 26.4
