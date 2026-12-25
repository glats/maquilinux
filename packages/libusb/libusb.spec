Name:           libusb
Version:        1.0.27
Release:        1.m264%{?dist}
Summary:        Library for accessing USB devices
License:        LGPL-2.1-or-later
URL:            https://libusb.info/
Source0:        https://github.com/libusb/libusb/releases/download/v%{version}/libusb-%{version}.tar.bz2
BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(udev)
%description
libusb is a library that provides generic access to USB devices. It is
intended to be used by developers to write USB device drivers in userspace.
%package devel
Summary:        Development files for libusb
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       pkgconfig
%description devel
Development files for libusb including headers and pkgconfig files.
%prep
%autosetup -p1
%build
%meson \
    -Dudev=enabled \
    -Dlog_level=info \
    -Dexamples=false \
    -Ddocumentation=false
%meson_build
%install
%meson_install
%files
%license COPYING
%doc README.md
%{_libdir}/libusb-1.0.so.*
%{_libdir}/libusb-1.0.so.*-gtk
%{_mandir}/man3/libusb*.3*
%files devel
%{_includedir}/libusb-1.0
%{_libdir}/libusb-1.0.so
%{_libdir}/pkgconfig/libusb-1.0.pc
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 1.0.27-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}