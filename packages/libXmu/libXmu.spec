%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%if "%{_target_cpu}" == "i686"
%global multilibdir /usr/lib/i386-linux-gnu
%else
%global multilibdir /usr/lib/x86_64-linux-gnu
%endif

%global source0_sha256 81a99e94c4501e81c427cbaa4a11748b584933e94b7a156830c3621256857bc4

Name:           libXmu
Version:        1.3.1
Release:        1.m264%{?dist}
Summary:        X.Org X11 miscellaneous utility library
License:        MIT
URL:            https://gitlab.freedesktop.org/xorg/lib/libxmu
ExclusiveArch:  x86_64 i686
Source0:        https://www.x.org/releases/individual/lib/libXmu-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  xorg-util-macros >= 1.12
BuildRequires:  xorgproto
BuildRequires:  libX11-devel
BuildRequires:  libXext-devel
BuildRequires:  libXt-devel >= 1.1
BuildRequires:  libtool

%if "%{_target_cpu}" == "x86_64"
Provides:       libXmu.so.6()(64bit)
Provides:       libXmuu.so.1()(64bit)
%endif

%description
The Xmu library contains miscellaneous utilities and helpers for X11
clients, and the smaller Xmuu subset depends only on libX11.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n %{name}-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%endif
%configure --disable-static --disable-docs --disable-unit-tests --libdir=%{multilibdir}
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
rm -f %{buildroot}%{multilibdir}/libXmu.so
rm -f %{buildroot}%{multilibdir}/libXmuu.so
%endif

%if "%{_target_cpu}" == "x86_64"
%package devel
Summary:        Development files for libXmu
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       libX11-devel
Requires:       libXt-devel

%description devel
Headers, linker files and pkg-config metadata for libXmu and libXmuu.

%files devel
%license COPYING
%{_includedir}/X11/Xmu/
%{multilibdir}/libXmu.so
%{multilibdir}/libXmuu.so
%{multilibdir}/pkgconfig/xmu.pc
%{multilibdir}/pkgconfig/xmuu.pc
%endif

%files
%license COPYING
%doc README.md ChangeLog
%{multilibdir}/libXmu.so.6*
%{multilibdir}/libXmuu.so.1*

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.3.1-1.m264
- Initial package for Maqui Linux 26.4
