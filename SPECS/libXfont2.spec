Name:           libXfont2
Version:        2.0.7
Release:        1.m264%{?dist}
Summary:        X11 font library used by the X server

%define debug_package        %{nil}
%define __debug_install_post %{nil}
%define __os_install_post    %{nil}

License:        MIT
URL:            https://www.x.org/
Source0:        https://xorg.freedesktop.org/archive/individual/lib/libXfont2-%{version}.tar.xz

%if "%{_target_cpu}" == "i686"
%global multilibdir /usr/lib/i386-linux-gnu
%else
%global multilibdir /usr/lib/x86_64-linux-gnu
%endif

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  xorg-util-macros
BuildRequires:  libfontenc-devel
BuildRequires:  freetype-devel
BuildRequires:  libX11-devel
BuildRequires:  zlib-devel

%description
libXfont2 provides the core font handling used by the X.Org server.

%package devel
Summary:        Development files for libXfont2
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and pkg-config metadata for libXfont2.

%prep
%setup -q -n libXfont2-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%if "%{_target_cpu}" == "i686"
%configure --libdir=%{multilibdir} --host=i686-pc-linux-gnu --disable-static --disable-devel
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
%{multilibdir}/libXfont2.so.2*

%files devel
%{_includedir}/X11/fonts/
%{multilibdir}/libXfont2.so
%{multilibdir}/pkgconfig/xfont2.pc

%changelog
* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 2.0.7-1.m264
- Initial package for Maqui Linux 26.4
