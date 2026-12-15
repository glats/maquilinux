Name:           grub
Version:        2.12
Release:        3.m264%{?dist}
Summary:        The GNU GRand Unified Bootloader

%define debug_package        %{nil}
%define __debug_install_post %{nil}
%define __os_install_post    %{nil}

License:        GPL-3.0-or-later
URL:            https://www.gnu.org/software/grub/
Source0:        https://ftp.gnu.org/gnu/grub/grub-%{version}.tar.xz
Patch0:         grub-2.12-optional-label.patch

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  flex
BuildRequires:  bison
BuildRequires:  gettext

%description
GRUB is the GNU bootloader capable of loading a wide variety of operating
systems and kernels.

%prep
%autosetup -p1 -n grub-%{version}
echo depends bli part_gpt > grub-core/extra_deps.lst

%build
unset CFLAGS CPPFLAGS CXXFLAGS LDFLAGS
mkdir -p build-efi build-pc

pushd build-efi
../configure \
    --prefix=%{_prefix} \
    --sysconfdir=%{_sysconfdir} \
    --with-platform=efi \
    --target=x86_64 \
    --disable-werror
make %{?_smp_mflags}
popd

pushd build-pc
../configure \
    --prefix=%{_prefix} \
    --sysconfdir=%{_sysconfdir} \
    --with-platform=pc \
    --target=i386 \
    --disable-efiemu \
    --disable-werror
make %{?_smp_mflags}
popd

%check
# Upstream does not recommend running tests in this environment.
:

%install
rm -rf %{buildroot}
make -C build-efi DESTDIR=%{buildroot} install
make -C build-pc DESTDIR=%{buildroot} install
if [ -f %{buildroot}/etc/bash_completion.d/grub ]; then
  install -d %{buildroot}/usr/share/bash-completion/completions
  mv -f %{buildroot}/etc/bash_completion.d/grub \
        %{buildroot}/usr/share/bash-completion/completions/
fi

rm -f %{buildroot}/usr/share/info/dir || :

cd %{buildroot}
find . \( -path ./usr/lib/grub/i386-pc -o -path ./usr/lib/grub/x86_64-efi \) -prune -o \( -type f -o -type l \) -print | sed 's|^\.||' > %{_builddir}/grub-files.list

%files -f %{_builddir}/grub-files.list
%defattr(-,root,root)
/usr/lib/grub/i386-pc/
/usr/lib/grub/x86_64-efi/

%changelog
* Mon Dec 14 2026 Maqui Linux <info@maquilinux.org> - 2.12-3.m264
- Allow grub-mkrescue to build EFI media without a default Apple label font.

* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2.12-2.m264
- Build the i386-pc and x86_64-efi platforms from separate build directories.
- Ship /usr/lib/grub/i386-pc/ and /usr/lib/grub/x86_64-efi/.

* Tue Dec 23 2025 Juan Cuzmar <juan.cuzmar.s@gmail.com> - 2.12-1.m264
- Initial packaging Initial packaging for Maqui Linux instructions.
