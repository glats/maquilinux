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

Name:           libXi
Version:        1.8.4
Release:        1.m264%{?dist}
Summary:        X Input extension library
License:        MIT
URL:            https://gitlab.freedesktop.org/xorg/lib/libxi
Source0:        https://xorg.freedesktop.org/archive/individual/lib/libXi-%{version}.tar.gz

BuildRequires:  pkgconf
BuildRequires:  xorgproto
BuildRequires:  libX11-devel
BuildRequires:  libXext-devel
BuildRequires:  libXfixes-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libXi.so.6()(64bit)
%endif

%description
X Input extension library.

%prep
%setup -q -n libXi-%{version}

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
Summary:        Development files for libXi
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libXi.

%files devel
%license COPYING
%{_includedir}/X11/extensions/XInput.h
%{_includedir}/X11/extensions/XInput2.h
%{multilibdir}/libXi.so
%{multilibdir}/pkgconfig/xi.pc
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libXi.so.6*
%{_mandir}/*
%{_docdir}/libXi/*.xml

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.8.4-1.m264
- Initial package for Maqui Linux 26.4