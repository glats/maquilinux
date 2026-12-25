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

Name:           libX11
Version:        1.8.10
Release:        1.m264%{?dist}
Summary:        X.Org X11 Library
License:        MIT
URL:            https://gitlab.freedesktop.org/xorg/lib/libx11
Source0:        https://www.x.org/releases/individual/lib/libX11-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  xorgproto
BuildRequires:  libxcb-devel
BuildRequires:  xcb-proto
BuildRequires:  xtrans
BuildRequires:  xorg-util-macros
BuildRequires:  libtool
BuildRequires:  gettext
BuildRequires:  perl

%if "%{_target_cpu}" == "x86_64"
Provides:       libX11.so.6()(64bit)
%endif

%description
Core X11 protocol client library.

%prep
%setup -q -n libX11-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --disable-static --libdir=%{multilibdir} --disable-specs
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --disable-static --libdir=%{multilibdir} --disable-specs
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
Summary:        Development files for libX11
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libX11.

%files devel
%license COPYING
%{_includedir}/X11/
%{multilibdir}/libX11.so
%{multilibdir}/libX11-xcb.so
%{multilibdir}/pkgconfig/x11.pc
%{multilibdir}/pkgconfig/x11-xcb.pc
%endif

%files
%license COPYING
%{multilibdir}/libX11.so.*
%{multilibdir}/libX11-xcb.so.*
%{_mandir}/*
%{_datadir}/X11/

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 1.8.10-1.m264
- Initial package for Maqui Linux 26.4