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

Name:           libxklavier
Version:        5.4
Release:        2.m264%{?dist}
Summary:        X keyboard configuration library
License:        LGPL-2.0-or-later
URL:            https://www.freedesktop.org/wiki/Software/LibXklavier/
Source0:        https://people.freedesktop.org/~svu/libxklavier-%{version}.tar.bz2

BuildRequires:  pkgconf
BuildRequires:  glib2-devel
BuildRequires:  libxml2-devel
BuildRequires:  libX11-devel
BuildRequires:  libXi-devel
BuildRequires:  libxkbfile-devel
BuildRequires:  iso-codes
BuildRequires:  gettext

%if "%{_target_cpu}" == "x86_64"
Provides:       libxklavier.so.16()(64bit)
%endif

%description
libxklavier is a library for X keyboard configuration, providing a high
level API over XKB and xmodmap for keyboard layouts and switching options.

%prep
%setup -q -n libxklavier-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --disable-static --disable-introspection --disable-vala --disable-gtk-doc --libdir=%{multilibdir}
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --disable-static --disable-introspection --disable-vala --disable-gtk-doc --libdir=%{multilibdir}
%endif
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
Summary:        Development files for libxklavier
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libxklavier.

%files devel
%license COPYING.LIB
%{_includedir}/libxklavier/
%{multilibdir}/libxklavier.so
%{multilibdir}/pkgconfig/libxklavier.pc
%endif

%files
%license COPYING.LIB
%doc AUTHORS NEWS README
%{multilibdir}/libxklavier.so.16*
%{_datadir}/gtk-doc/html/libxklavier/

%changelog
* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 5.4-2.m264
- Rebuild so pkgconfig(libxklavier) is generated from the multiarch
  pkgconfig directory.

* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 5.4-1.m264
- Initial package for Maqui Linux 26.4
