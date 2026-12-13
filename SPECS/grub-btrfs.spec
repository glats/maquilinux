Name:           grub-btrfs
Version:        4.15.2
Release:        1.m264%{?dist}
Summary:        Include btrfs snapshots in GRUB menu
License:        GPL-3.0-or-later
URL:            https://github.com/Antynea/grub-btrfs
Source0:        https://github.com/Antynea/grub-btrfs/archive/refs/tags/%{version}.tar.gz
BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  grub2-common
BuildRequires:  btrfs-progs
BuildRequires:  snapper
BuildRequires:  coreutils
BuildRequires:  sed
BuildRequires:  gawk
BuildRequires:  grep
BuildRequires:  findutils
%description
grub-btrfs is a tool that automatically adds btrfs snapshots to the GRUB boot
menu, allowing users to boot into previous system states. It integrates with
snapper to detect and display snapshots in the GRUB menu.
%prep
%autosetup -p1
%build
make
%install
make install DESTDIR=%{buildroot} PREFIX=%{_prefix} SYSCONFDIR=%{_sysconfdir} SYSTEMDDIR=%{_unitdir}
%files
%license LICENSE
%doc README.md
%{_sbindir}/grub-btrfsd
%{_sysconfdir}/default/grub-btrfs
%config(noreplace) %{_sysconfdir}/grub.d/41_snapshots-btrfs
%{_unitdir}/grub-btrfsd.service
%{_unitdir}/grub-btrfs.path
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 4.15.2-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}