Name:           libfontenc
Version:        1.1.8
Release:        1.m264%{?dist}
Summary:        X11 font encoding library

%define debug_package        %{nil}
%define __debug_install_post %{nil}
%define __os_install_post    %{nil}

License:        MIT
URL:            https://www.x.org/
Source0:        https://xorg.freedesktop.org/archive/individual/lib/libfontenc-%{version}.tar.xz

%if "%{_target_cpu}" == "i686"
%global multilibdir /usr/lib/i386-linux-gnu
%else
%global multilibdir /usr/lib/x86_64-linux-gnu
%endif

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  xorg-util-macros
BuildRequires:  zlib-devel

%description
libfontenc is a library that helps font-related applications deal with
font encodings.

%package devel
Summary:        Development files for libfontenc
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and pkg-config metadata for libfontenc.

%prep
%setup -q -n libfontenc-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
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
%{multilibdir}/libfontenc.so.1*

%files devel
%{_includedir}/X11/fonts/fontenc.h
%{multilibdir}/libfontenc.so
%{multilibdir}/pkgconfig/fontenc.pc

%changelog
* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 1.1.8-1.m264
- Initial package for Maqui Linux 26.4
