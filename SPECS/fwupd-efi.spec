Name:           fwupd-efi
Version:        1.3
Release:        1.m264%{?dist}
Summary:        UEFI capsule update binaries for fwupd
License:        LGPL-2.1-or-later
URL:            https://github.com/fwupd/fwupd-efi
Source0:        https://github.com/fwupd/fwupd-efi/releases/download/%{version}/fwupd-efi-%{version}.tar.xz
BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  gnu-efi
BuildRequires:  pesign
BuildRequires:  sbsigntools
%description
fwupd-efi provides UEFI capsule update binaries for use with fwupd. These
binaries are used to update firmware on UEFI systems.
%prep
%autosetup -p1
%build
make
%install
make install DESTDIR=%{buildroot} PREFIX=%{_prefix} LIBDIR=%{_libdir}
%files
%license COPYING
%doc README.md
%{_libdir}/fwupd/efi/*.efi
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 1.3-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}