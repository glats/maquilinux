%global source0_sha256 64926eebf90092dca21b14259a5301b7b98e7b1943e8a201c7d726084809b527
%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           dosfstools
Version:        4.2
Release:        1.m264%{?dist}
Summary:        Utilities for creating, checking and labeling FAT filesystems
ExclusiveArch:  x86_64

License:        GPL-3.0-or-later
URL:            https://github.com/dosfstools/dosfstools
Source0:        https://github.com/dosfstools/dosfstools/releases/download/v%{version}/dosfstools-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf

%description
dosfstools provides mkfs.fat, fsck.fat and fatlabel for FAT12, FAT16 and
FAT32 filesystems. The installer uses mkfs.fat to create the EFI System
Partition.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%autosetup -n dosfstools-%{version}

%build
./configure \
    --prefix=%{_prefix} \
    --sbindir=%{_sbindir} \
    --docdir=%{_prefix}/share/doc/dosfstools \
    --enable-compat-symlinks
make %{?_smp_mflags}

%install
rm -rf %{buildroot}
make DESTDIR=%{buildroot} install

%files
%defattr(-,root,root,-)
%{_sbindir}/*
%{_prefix}/share/doc/dosfstools
%{_mandir}/man8/*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 4.2-1.m264
- Initial Maqui Linux release with m264 tag
