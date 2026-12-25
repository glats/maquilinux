%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 27137ff1bb1c53a90d2308b8a6b203e5d07f13a644a0d950f3ead7bb9cf1e241

Name:           pluma
Version:        1.28.1
Release:        1.m264%{?dist}
Summary:        MATE text editor
License:        GPL-2.0-or-later
URL:            https://mate-desktop.org/
ExclusiveArch:  x86_64
Source0:        https://github.com/mate-desktop/pluma/releases/download/v%{version}/pluma-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  intltool
BuildRequires:  itstool
BuildRequires:  yelp-tools
BuildRequires:  glib2-devel >= 2.50.0
BuildRequires:  gtk3-devel >= 3.22.0
BuildRequires:  gtksourceview4-devel >= 4.0.2
BuildRequires:  mate-desktop-devel >= 1.27.1
BuildRequires:  libpeas-devel >= 1.2.0
BuildRequires:  libxml2-devel >= 2.5.0
BuildRequires:  enchant2-devel >= 1.6.0
BuildRequires:  iso-codes
BuildRequires:  libICE-devel
BuildRequires:  libSM-devel
BuildRequires:  libX11-devel
Requires:       iso-codes
Requires:       mate-desktop

%description
pluma is the MATE text editor, supporting syntax highlighting, plugins
and a multiple document interface.

%package devel
Summary:        Development files for pluma
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and the pkg-config file for building pluma plugins.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n pluma-%{version}
%{__sed} -i "s/HAVE_GIREPOSITORY_2/HAVE_GIREPOSITORY_2_DISABLED/g" configure

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static --disable-gtk-doc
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
%doc README.md NEWS
%{_bindir}/pluma
%{_libexecdir}/pluma
%{multilibdir}/pluma/
%{_datadir}/pluma/
%{_datadir}/glib-2.0/schemas/*.gschema.xml
%{_datadir}/applications/pluma.desktop
%{_datadir}/metainfo/pluma.appdata.xml
%{_datadir}/help/*/pluma/
%{_mandir}/man1/pluma.1*
%{_datadir}/locale/*/LC_MESSAGES/pluma.mo
%{multilibdir}/girepository-1.0/Pluma-1.0.typelib
%{_datadir}/gtk-doc/html/pluma/

%files devel
%{_includedir}/pluma/
%{multilibdir}/pkgconfig/pluma.pc
%{_datadir}/gir-1.0/Pluma-1.0.gir

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.28.1-1.m264
- Initial package for Maqui Linux 26.4
