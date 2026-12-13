%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir %{_prefix}/lib/%{_target_cpu}-linux-gnu

Name:           lzo
Version:        2.10
Release:        1.m264%{?dist}
Summary:        Data compression library with very fast compression and decompression
ExclusiveArch:  x86_64

%if "%{_target_cpu}" == "x86_64"
Provides:       liblzo2.so.2()(64bit)
%endif

License:        GPL-2.0-or-later
URL:            https://www.oberhumer.com/opensource/lzo/
Source0:        https://www.oberhumer.com/opensource/lzo/download/lzo-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make

%description
LZO is a portable lossless data compression library that favors speed over
compression ratio. btrfs-progs uses it for LZO compressed extents.

%package devel
Summary:        Development files for lzo
Requires:       %{name} = %{version}-%{release}

%description devel
Headers, pkg-config metadata and the unversioned shared library symlink
for developing against liblzo2.

%prep
%autosetup -n lzo-%{version}

%build
./configure \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --enable-shared \
    --disable-static
make %{?_smp_mflags}

%install
rm -rf %{buildroot}
make DESTDIR=%{buildroot} install

rm -f %{buildroot}%{multilibdir}/liblzo2.la

%post
%{_sbindir}/ldconfig

%postun
%{_sbindir}/ldconfig

%files
%defattr(-,root,root,-)
%{multilibdir}/liblzo2.so.*
%{_prefix}/share/doc/lzo

%files devel
%defattr(-,root,root,-)
%{_includedir}/lzo
%{multilibdir}/liblzo2.so
%{multilibdir}/pkgconfig/lzo2.pc

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2.10-1.m264
- Initial Maqui Linux release with m264 tag
