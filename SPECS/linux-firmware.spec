%global debug_package %{nil}

Name:           linux-firmware
Version:        20261124
Release:        1.m264%{?dist}
Summary:        Firmware for Linux kernel drivers
License:        GPL-2.0-only AND GPL-2.0-or-later AND MIT AND BSD-3-Clause AND Redistributable, no modification permitted
URL:            https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/
Source0:        https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/snapshot/linux-firmware-%{version}.tar.gz

BuildRequires:  maquilinux-macros
Requires:       maquilinux-macros

%description
This package contains firmware files for Linux kernel drivers. It includes
firmware for various hardware devices such as network adapters, graphics
cards, and other peripherals.

%prep
%autosetup -n linux-firmware-%{version}

%build
# No build step for firmware

%install
rm -rf %{buildroot}

# Install all firmware files
install -d -m 0755 %{buildroot}/usr/lib/firmware
cp -a * %{buildroot}/usr/lib/firmware/ 2>/dev/null || true

# Remove non-firmware files
rm -f %{buildroot}/usr/lib/firmware/*.txt
rm -f %{buildroot}/usr/lib/firmware/*.md
rm -f %{buildroot}/usr/lib/firmware/*.rst
rm -f %{buildroot}/usr/lib/firmware/COPYING*
rm -f %{buildroot}/usr/lib/firmware/LICENSE*
rm -f %{buildroot}/usr/lib/firmware/Makefile*
rm -f %{buildroot}/usr/lib/firmware/README*
rm -rf %{buildroot}/usr/lib/firmware/.git*

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/linux-firmware-files.list

%files -f %{_builddir}/linux-firmware-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 20261124-1.m264
- Initial Maqui Linux release with m264 tag