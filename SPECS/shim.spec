Name:           shim
Version:        15.8
Release:        1.m264%{?dist}
Summary:        First-stage UEFI bootloader for Secure Boot
License:        BSD-3-Clause
URL:            https://github.com/rhboot/shim
Source0:        https://github.com/rhboot/shim/releases/download/%{version}/shim-%{version}.tar.gz
BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  gnu-efi
BuildRequires:  openssl-devel
%description
shim is a first-stage UEFI bootloader that allows booting signed bootloaders
on UEFI systems with Secure Boot enabled. It is designed to be signed by
Microsoft's UEFI CA and then used to chain-load a distribution's bootloader
(such as GRUB) which is signed by the distribution's own key.

This package builds shim UNSIGNED. The signed shim package (shim-signed)
must be built by the signer role on a secure machine using the Maqui
Secure Boot key created in a user-run ceremony.
%prep
%autosetup -p1
%build
make VENDOR_CERT_FILE= LIBDIR=%{_libdir} \
    EFI_DIR=%{_libdir}/efi \
    SBAT_GENERATE=true
%install
make install DESTDIR=%{buildroot} LIBDIR=%{_libdir} \
    EFI_DIR=%{_libdir}/efi
%files
%license LICENSE
%doc README.md
%{_libdir}/efi/shimx64.efi
%{_libdir}/efi/shimia32.efi
%{_libdir}/efi/mmx64.efi
%{_libdir}/efi/mmia32.efi
%{_libdir}/efi/fbx64.efi
%{_libdir}/efi/fbia32.efi
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 15.8-1.m264
- Initial package for Maqui Linux (UNSIGNED)

%global debug_package %{nil}