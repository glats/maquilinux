%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir %{_prefix}/lib/%{_target_cpu}-linux-gnu

Name:           cryptsetup
Version:        2.8.9
Release:        1.m264%{?dist}
Summary:        Utilities for LUKS, dm-crypt, dm-verity and dm-integrity volumes
ExclusiveArch:  x86_64

%if "%{_target_cpu}" == "x86_64"
Provides:       libcryptsetup.so.12()(64bit)
%endif

License:        GPL-2.0-or-later WITH cryptsetup-OpenSSL-exception AND LGPL-2.1-or-later WITH cryptsetup-OpenSSL-exception
URL:            https://gitlab.com/cryptsetup/cryptsetup
Source0:        https://www.kernel.org/pub/linux/utils/cryptsetup/v2.8/cryptsetup-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  util-linux
BuildRequires:  lvm2
BuildRequires:  json-c-devel
BuildRequires:  openssl-devel
BuildRequires:  popt-devel
BuildRequires:  argon2-devel
Requires:       util-linux
Requires:       lvm2
Requires:       json-c
Requires:       openssl
Requires:       popt
Requires:       argon2

%description
cryptsetup manages encrypted block devices: LUKS1 and LUKS2 volumes,
plain dm-crypt, dm-verity and dm-integrity. It uses OpenSSL as the crypto
backend and libargon2 for the LUKS2 key derivation function. The installer
uses it for full-disk encryption of the root filesystem.

%package devel
Summary:        Development files for libcryptsetup
Requires:       %{name} = %{version}-%{release}

%description devel
Headers, pkg-config metadata and the unversioned shared library symlink
for developing against libcryptsetup.

%prep
%autosetup -n cryptsetup-%{version}

%build
export PKG_CONFIG_PATH=%{multilibdir}/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig
./configure \
    --prefix=%{_prefix} \
    --sysconfdir=%{_sysconfdir} \
    --sbindir=%{_sbindir} \
    --libdir=%{multilibdir} \
    --disable-static \
    --disable-asciidoc \
    --disable-ssh-token \
    --disable-udev \
    --disable-selinux \
    --disable-nls \
    --enable-libargon2 \
    --with-crypto_backend=openssl \
    --with-tmpfilesdir=%{_prefix}/lib/tmpfiles.d
make %{?_smp_mflags}

%install
rm -rf %{buildroot}
make DESTDIR=%{buildroot} install

rm -f %{buildroot}%{multilibdir}/libcryptsetup.la
rm -rf %{buildroot}%{_prefix}/lib/tmpfiles.d

rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/cryptsetup-all.list
grep -E '^/usr/include/|/pkgconfig/|\.so$' %{_builddir}/cryptsetup-all.list > %{_builddir}/cryptsetup-devel.list || :
grep -vxFf %{_builddir}/cryptsetup-devel.list %{_builddir}/cryptsetup-all.list > %{_builddir}/cryptsetup-runtime.list

%post
%{_sbindir}/ldconfig

%postun
%{_sbindir}/ldconfig

%files -f %{_builddir}/cryptsetup-runtime.list
%defattr(-,root,root,-)

%files devel -f %{_builddir}/cryptsetup-devel.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2.8.9-1.m264
- Initial Maqui Linux release with m264 tag
