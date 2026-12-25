Name:           libXshmfence
Version:        1.3.3
Release:        1.m264%{?dist}
Summary:        X11 shared memory fences library

%define debug_package        %{nil}
%define __debug_install_post %{nil}
%define __os_install_post    %{nil}

License:        MIT
URL:            https://www.x.org/
Source0:        libXshmfence-%{version}.tar.gz

%if "%{_target_cpu}" == "i686"
%global multilibdir /usr/lib/i386-linux-gnu
%else
%global multilibdir /usr/lib/x86_64-linux-gnu
%endif

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  xorg-util-macros
BuildRequires:  libtool
BuildRequires:  libX11-devel

%description
libXshmfence provides a simple library that exposes X11 shared memory fences.

%package devel
Summary:        Development files for libXshmfence
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and pkg-config metadata for libXshmfence.

%prep
%setup -q -n libxshmfence-libxshmfence-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
autoreconf -fiv
%if "%{_target_cpu}" == "i686"
%configure --libdir=%{multilibdir} --host=i686-pc-linux-gnu --disable-static
%else
%configure --libdir=%{multilibdir} --disable-static
%endif
make %{?_smp_mflags}

%install
rm -rf %{buildroot}
make DESTDIR=%{buildroot} install
find %{buildroot} -name '*.la' -delete

%files
%license COPYING
%{multilibdir}/libxshmfence.so.1*

%files devel
%{_includedir}/X11/xshmfence.h
%{multilibdir}/libxshmfence.so
%{multilibdir}/pkgconfig/xshmfence.pc

%changelog
* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 1.3.3-1.m264
- Initial package for Maqui Linux 26.4
