%global debug_package %{nil}

Name:           intel-microcode
Version:        20261110
Release:        1.m264%{?dist}
Summary:        Processor microcode firmware for Intel CPUs
License:        Redistributable, no modification permitted
URL:            https://github.com/intel/Intel-Linux-Processor-Microcode-Data-Files
Source0:        https://github.com/intel/Intel-Linux-Processor-Microcode-Data-Files/archive/refs/tags/microcode-%{version}.tar.gz
Source1:        intel-microcode-early.dracut

BuildRequires:  maquilinux-macros
Requires:       maquilinux-macros
Requires:       dracut

%description
Intel microcode firmware for Intel CPUs. This package includes the
microcode data files and a dracut configuration for early microcode
loading during initramfs boot.

%prep
%autosetup -n Intel-Linux-Processor-Microcode-Data-Files-microcode-%{version}

%build
# No build step for microcode

%install
rm -rf %{buildroot}

# Install microcode files
install -d -m 0755 %{buildroot}/usr/lib/firmware/intel-ucode
cp -a intel-ucode/* %{buildroot}/usr/lib/firmware/intel-ucode/

# Install dracut config for early microcode loading
install -d -m 0755 %{buildroot}/etc/dracut.conf.d
install -m 0644 %{SOURCE1} %{buildroot}/etc/dracut.conf.d/99-intel-microcode.conf

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | awk '
    $0 == "/etc/dracut.conf.d/99-intel-microcode.conf" { print "%%config(noreplace) " $0; next }
                                                     { print }
' > %{_builddir}/intel-microcode-files.list

%files -f %{_builddir}/intel-microcode-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 20261110-1.m264
- Initial Maqui Linux release with m264 tag
- Dracut early microcode loading via drop-in config