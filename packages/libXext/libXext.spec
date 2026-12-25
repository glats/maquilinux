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

Name:           libXext
Version:        1.3.6
Release:        1.m264%{?dist}
Summary:        X.Org X11 Miscellaneous Extensions Library
License:        MIT
URL:            https://gitlab.freedesktop.org/xorg/lib/libxext
Source0:        https://www.x.org/releases/individual/lib/libXext-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  xorgproto
BuildRequires:  libX11-devel
BuildRequires:  xorg-util-macros
BuildRequires:  libtool
BuildRequires:  gettext
BuildRequires:  perl

%if "%{_target_cpu}" == "x86_64"
Provides:       libXext.so.6()(64bit)
%endif

%description
X.Org X11 Extension Library.

%prep
%setup -q -n libXext-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --disable-static --libdir=%{multilibdir}
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --disable-static --libdir=%{multilibdir}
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
Summary:        Development files for libXext
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libXext.

%files devel
%license COPYING
%{_includedir}/X11/extensions/
%{multilibdir}/libXext.so
%{multilibdir}/pkgconfig/xext.pc
%endif

%files
%license COPYING
%{multilibdir}/libXext.so.*
%{_mandir}/*
%{_docdir}/libXext/*.xml

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 1.3.6-1.m264
- Initial package for Maqui Linux 26.4