Name:           xf86-input-libinput
Version:        1.5.0
Release:        1.m264%{?dist}
Summary:        X.Org libinput input driver

%define debug_package        %{nil}
%define __debug_install_post %{nil}
%define __os_install_post    %{nil}

License:        MIT
URL:            https://www.x.org/
Source0:        https://xorg.freedesktop.org/archive/individual/driver/xf86-input-libinput-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  xorg-util-macros
BuildRequires:  xorg-server-devel
BuildRequires:  libinput-devel

%description
This package provides the libinput driver for the X.Org X server. It handles
keyboards, touchpads, mice and touchscreens through libinput.

%prep
%setup -q -n xf86-input-libinput-%{version}

%build
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --disable-static
make %{?_smp_mflags}

%install
rm -rf %{buildroot}
make DESTDIR=%{buildroot} install
find %{buildroot} -name '*.la' -delete

%files
%license COPYING
%{_libdir}/xorg/modules/input/libinput_drv.so
%{_mandir}/man4/libinput.4*
%{_includedir}/xorg/libinput-properties.h
%{_libdir}/pkgconfig/xorg-libinput.pc
%{_datadir}/X11/xorg.conf.d/40-libinput.conf

%changelog
* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 1.5.0-1.m264
- Initial package for Maqui Linux 26.4
