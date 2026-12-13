Name:           fwupd
Version:        1.9.22
Release:        1.m264%{?dist}
Summary:        Firmware update daemon
License:        LGPL-2.1-or-later
URL:            https://fwupd.org/
Source0:        https://github.com/fwupd/fwupd/releases/download/%{version}/fwupd-%{version}.tar.xz
BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(glib-2.0)
BuildRequires:  pkgconfig(gio-2.0)
BuildRequires:  pkgconfig(gobject-2.0)
BuildRequires:  pkgconfig(libxmlb)
BuildRequires:  pkgconfig(libjcat)
BuildRequires:  pkgconfig(libusb-1.0)
BuildRequires:  pkgconfig(libgcrypt)
BuildRequires:  pkgconfig(libgudev-1.0)
BuildRequires:  pkgconfig(libsystemd)
BuildRequires:  pkgconfig(libarchive)
BuildRequires:  pkgconfig(libcurl)
BuildRequires:  pkgconfig(libostree-1)
BuildRequires:  pkgconfig(modemmanager)
BuildRequires:  pkgconfig(libmbim)
BuildRequires:  pkgconfig(libqmi)
BuildRequires:  pkgconfig(libdrm)
BuildRequires:  pkgconfig(libpciaccess)
BuildRequires:  pkgconfig(json-glib-1.0)
BuildRequires:  pkgconfig(appstream)
BuildRequires:  pkgconfig(gio-unix-2.0)
BuildRequires:  pkgconfig(polkit-gobject-1)
BuildRequires:  pkgconfig(libefivar)
BuildRequires:  pkgconfig(libfwupdplugin)
BuildRequires:  pkgconfig(libfwupd)
BuildRequires:  pkgconfig(libfwupdplugin)
BuildRequires:  gperf
BuildRequires:  python3-devel
BuildRequires:  vala
BuildRequires:  bash-completion
%description
fwupd is a daemon that allows firmware to be updated on Linux systems. It
provides a D-Bus interface for managing firmware updates and integrates with
the LVFS (Linux Vendor Firmware Service) for downloading firmware updates.
%package libs
Summary:        fwupd shared libraries
%description libs
Shared libraries for fwupd.
%package devel
Summary:        Development files for fwupd
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       pkgconfig
%description devel
Development files for fwupd including headers and pkgconfig files.
%package plugin
Summary:        fwupd plugin
Requires:       %{name}%{?_isa} = %{version}-%{release}
%description plugin
fwupd plugin for firmware updates.
%prep
%autosetup -p1
%build
%meson \
    -Ddocs=false \
    -Dman=true \
    -Dtests=false \
    -Dplugin_dell=enabled \
    -Dplugin_hp=enabled \
    -Dplugin_lenovo=enabled \
    -Dplugin_msr=enabled \
    -Dplugin_nvidia=enabled \
    -Dplugin_uefi=enabled \
    -Dplugin_uefi_capsule=enabled \
    -Dplugin_redfish=enabled \
    -Dplugin_synaptics=enabled \
    -Dplugin_wacom=enabled \
    -Dplugin_logitech=enabled \
    -Dplugin_rmi=enabled \
    -Dplugin_amdgpu=enabled \
    -Dplugin_intel_gop=enabled \
    -Dplugin_nvidia_gpu=enabled \
    -Dplugin_uefi_pk=enabled \
    -Dlvfs=enabled \
    -Dbackend_fwupd=uefi
%meson_build
%install
%meson_install
%files
%license COPYING
%doc README.md
%{_bindir}/fwupdmgr
%{_bindir}/fwupdtool
%{_sbindir}/fwupd
%{_libdir}/fwupd
%{_libexecdir}/fwupd
%{_libdir}/libfwupd.so.*
%{_libdir}/libfwupdplugin.so.*
%{_mandir}/man1/fwupdmgr.1*
%{_mandir}/man1/fwupdtool.1*
%{_mandir}/man8/fwupd.8*
%dir %{_sysconfdir}/fwupd
%config(noreplace) %{_sysconfdir}/fwupd/*.conf
%{_datadir}/dbus-1/system-services/org.freedesktop.fwupd.service
%{_datadir}/polkit-1/actions/org.freedesktop.fwupd.policy
%{_datadir}/metainfo/org.freedesktop.fwupd.metainfo.xml
%files libs
%{_libdir}/libfwupd.so.*
%{_libdir}/libfwupdplugin.so.*
%files devel
%{_includedir}/fwupd
%{_includedir}/fwupdplugin
%{_libdir}/libfwupd.so
%{_libdir}/libfwupdplugin.so
%{_libdir}/pkgconfig/fwupd.pc
%{_libdir}/pkgconfig/fwupdplugin.pc
%{_datadir}/gir-1.0/Fwupd-*.gir
%{_datadir}/gir-1.0/FwupdPlugin-*.gir
%{_datadir}/vala/vapi/fwupd.*
%{_datadir}/vala/vapi/fwupdplugin.*
%files plugin
%{_libdir}/fwupd/plugins/
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 1.9.22-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}