%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           maqui-installer
Version:        1.0
Release:        1.m264%{?dist}
Summary:        Maqui Linux installer for the live image
BuildArch:      noarch

License:        MIT
URL:            https://maquilinux.org
Source0:        maqui-install
Source1:        maqui-autorun.initd

Requires:       bash
Requires:       util-linux
Requires:       e2fsprogs
Requires:       dosfstools
Requires:       btrfs-progs
Requires:       cryptsetup
Requires:       grub
Requires:       efibootmgr
Requires:       dracut
Requires:       squashfs-tools
Requires:       kbd
Requires:       tzdata
Requires:       shadow
Requires:       openssl

%description
maqui-install installs Maqui Linux from the live image onto a disk:
partitioning, optional LUKS encryption, ext4 or btrfs root, bootloader and
first-boot configuration. The maqui-autorun OpenRC script runs the
qualification hooks and the unattended install of a disposable QEMU guest.
This package does not enable maqui-autorun.

%prep

%build

%install
rm -rf %{buildroot}
install -D -m 0755 %{SOURCE0} %{buildroot}/usr/sbin/maqui-install
install -D -m 0755 %{SOURCE1} %{buildroot}/etc/init.d/maqui-autorun

%files
%defattr(-,root,root,-)
/usr/sbin/maqui-install
/etc/init.d/maqui-autorun

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.0-1.m264
- Initial Maqui Linux release with m264 tag
