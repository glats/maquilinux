%global source0_sha256 2b195f912aa353f0d11f21f207684c91460fbc37f9a4f2673e63e5e32d108b10
%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global efibootmgr_make EFIDIR=maqui prefix=%{_prefix} CFLAGS=-O2

Name:           efibootmgr
Version:        18
Release:        1.m264%{?dist}
Summary:        Tool to manage the UEFI boot manager entries
ExclusiveArch:  x86_64

License:        GPL-2.0-or-later
URL:            https://github.com/rhboot/efibootmgr
Source0:        https://github.com/rhboot/efibootmgr/releases/download/%{version}/efibootmgr-%{version}.tar.bz2

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  efivar-devel
BuildRequires:  popt-devel
Requires:       efivar

%description
efibootmgr creates, deletes, reorders and inspects the UEFI boot entries
stored in the firmware through efivarfs. The installer uses it to register
the Maqui Linux boot entry.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%autosetup -n efibootmgr-%{version}

%build
export PKG_CONFIG_PATH=/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig
make %{?_smp_mflags} %{efibootmgr_make}

%install
export PKG_CONFIG_PATH=/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig
rm -rf %{buildroot}
make install DESTDIR=%{buildroot} %{efibootmgr_make}

%files
%defattr(-,root,root,-)
%license COPYING
%{_sbindir}/efibootmgr
%{_sbindir}/efibootdump
%{_mandir}/man8/efibootmgr.8*
%{_mandir}/man8/efibootdump.8*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 18-1.m264
- Initial Maqui Linux release with m264 tag
