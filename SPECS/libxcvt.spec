Name:           libxcvt
Version:        0.1.3
Release:        1.m264%{?dist}
Summary:        VESA CVT standard timing modelines generator

%define debug_package        %{nil}
%define __debug_install_post %{nil}
%define __os_install_post    %{nil}

License:        MIT
URL:            https://www.x.org/
Source0:        https://xorg.freedesktop.org/archive/individual/lib/libxcvt-%{version}.tar.xz

%if "%{_target_cpu}" == "i686"
%global multilibdir /usr/lib/i386-linux-gnu
%else
%global multilibdir /usr/lib/x86_64-linux-gnu
%endif

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf

%description
libxcvt is the library implementation of the VESA CVT standard timing
modelines generator.

%package devel
Summary:        Development files for libxcvt
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and pkg-config metadata for libxcvt.

%prep
%setup -q -n libxcvt-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%if "%{_target_cpu}" == "i686"
CC="gcc -m32" meson setup build \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --buildtype=plain
%else
meson setup build \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --buildtype=plain
%endif
ninja -C build

%install
rm -rf %{buildroot}
DESTDIR=%{buildroot} ninja -C build install

%files
%license COPYING
%{multilibdir}/libxcvt.so.0*
%{_bindir}/cvt
%{_mandir}/man1/cvt.1*

%files devel
%{_includedir}/libxcvt/
%{multilibdir}/libxcvt.so
%{multilibdir}/pkgconfig/libxcvt.pc

%changelog
* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 0.1.3-1.m264
- Initial package for Maqui Linux 26.4
