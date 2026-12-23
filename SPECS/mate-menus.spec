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

%global source0_sha256 cf40c75c7d6f0aad1d4969828fc62025c6222bc6a84f0bb9d6ead7e45970508d

Name:           mate-menus
Version:        1.28.0
Release:        1.m264%{?dist}
Summary:        MATE Menu library implementing freedesktop.org menu spec
License:        LGPL-2.1-or-later
URL:            https://mate-desktop.org/
Source0:        https://github.com/mate-desktop/mate-menus/releases/download/v%{version}/mate-menus-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  glib2-devel
BuildRequires:  gobject-introspection-devel
BuildRequires:  intltool
BuildRequires:  gettext

%if "%{_target_cpu}" == "x86_64"
Provides:       libmate-menu.so.2()(64bit)
%endif

%description
The mate-menus package contains the libmate-menu library, which implements
the freedesktop.org desktop menu specification for MATE.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n mate-menus-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib64/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib64/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%endif
%configure --disable-static --libdir=%{multilibdir} --enable-introspection=yes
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
Summary:        Development files for mate-menus
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against mate-menus.

%files devel
%license COPYING
%{_includedir}/mate-menus/
%{multilibdir}/libmate-menu.so
%{multilibdir}/pkgconfig/libmate-menu.pc
%{_datadir}/gir-1.0/MateMenu-2.0.gir
%endif

%files
%license COPYING
%doc README NEWS
%{multilibdir}/libmate-menu.so.2*
%{multilibdir}/girepository-1.0/MateMenu-2.0.typelib
%{_datadir}/mate/desktop-directories/
%{_datadir}/mate-menus/
%{_datadir}/locale/*/LC_MESSAGES/mate-menus.mo
%config(noreplace) %{_sysconfdir}/xdg/menus/mate-applications.menu
%config(noreplace) %{_sysconfdir}/xdg/menus/mate-preferences-categories.menu
%config(noreplace) %{_sysconfdir}/xdg/menus/mate-settings.menu

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.28.0-1.m264
- Build from the upstream release tarball with autotools and a pinned digest

* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 1.28.0-1.m264
- Initial package for Maqui Linux 26.4
