%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%if "%{_target_cpu}" == "i686"
%global multilibdir /usr/lib/i386-linux-gnu
%global enable_devel 0
%else
%global multilibdir /usr/lib/x86_64-linux-gnu
%global enable_devel 1
%endif

%global source0_sha256 32bb4b792014b391c1e1b8ae9c18a82b4d447650984b4cba7d28e95564964aa2

Name:           mate-desktop
Version:        1.28.2
Release:        1.m264%{?dist}
Summary:        Core desktop library for MATE
License:        LGPL-2.1-or-later
URL:            https://mate-desktop.org/
Source0:        https://github.com/mate-desktop/mate-desktop/releases/download/v%{version}/mate-desktop-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  glib2-devel
BuildRequires:  gtk3-devel
BuildRequires:  dconf-devel
BuildRequires:  libxml2-devel
BuildRequires:  iso-codes
BuildRequires:  intltool
BuildRequires:  gettext
BuildRequires:  gobject-introspection-devel
BuildRequires:  startup-notification-devel
BuildRequires:  libX11-devel
BuildRequires:  libXrandr-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libmate-desktop-2.so.17()(64bit)
Provides:       libmate-desktop-2.so.17(mate-desktop-2)(64bit)
%endif

%description
The mate-desktop package contains the core desktop library for MATE,
providing common API for various MATE modules.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n mate-desktop-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib64/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib64/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%endif
%configure --disable-static --libdir=%{multilibdir} --enable-introspection=yes --disable-gtk-doc
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for mate-desktop
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against mate-desktop.

%files devel
%license COPYING
%{_includedir}/mate-desktop-2.0/
%{multilibdir}/libmate-desktop-2.so
%{multilibdir}/pkgconfig/mate-desktop-2.0.pc
%{_datadir}/gir-1.0/MateDesktop-2.0.gir
%{_datadir}/gtk-doc/html/mate-desktop/
%endif

%files
%license COPYING
%doc README NEWS
%{multilibdir}/libmate-desktop-2.so.17*
%{multilibdir}/girepository-1.0/MateDesktop-2.0.typelib
%{_datadir}/libmate-desktop/
%{_datadir}/glib-2.0/schemas/org.mate.*.gschema.xml
%{_datadir}/locale/*/LC_MESSAGES/mate-desktop.mo
%if "%{_target_cpu}" == "x86_64"
%{_bindir}/mate-about
%{_bindir}/mate-color-select
%{_datadir}/applications/mate-about.desktop
%{_datadir}/applications/mate-color-select.desktop
%{_datadir}/icons/hicolor/*/apps/mate-desktop*
%{_datadir}/mate-about/
%{_datadir}/man/man1/mate-about.1*
%{_datadir}/man/man1/mate-color-select.1*
%{_datadir}/xdg-desktop-portal/mate-portals.conf
%endif

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.28.2-1.m264
- Build from the upstream release tarball with autotools and a pinned digest

* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 1.28.2-1.m264
- Initial package for Maqui Linux 26.4
