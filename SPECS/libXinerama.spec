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

Name:           libXinerama
Version:        1.1.6
Release:        1.m264%{?dist}
Summary:        Xinerama extension library
License:        MIT
URL:            https://gitlab.freedesktop.org/xorg/lib/libxinerama
Source0:        https://xorg.freedesktop.org/archive/individual/lib/libXinerama-%{version}.tar.gz

BuildRequires:  pkgconf
BuildRequires:  xorgproto
BuildRequires:  libX11-devel
BuildRequires:  libXext-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libXinerama.so.1()(64bit)
%endif

%description
Xinerama extension library for multi-head display support.

%prep
%setup -q -n libXinerama-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static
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
Summary:        Development files for libXinerama
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libXinerama.

%files devel
%license COPYING
%{_includedir}/X11/extensions/Xinerama.h
%{_includedir}/X11/extensions/panoramiXext.h
%{multilibdir}/libXinerama.so
%{multilibdir}/pkgconfig/xinerama.pc
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libXinerama.so.1*
%{_mandir}/man3/Xinerama*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.1.6-1.m264
- Initial package for Maqui Linux 26.4