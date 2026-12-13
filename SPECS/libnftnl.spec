%global debug_package %{nil}

Name:           libnftnl
Version:        1.3.2
Release:        1.m264%{?dist}
Summary:        Netfilter nftables userspace API library
License:        GPL-2.0-or-later
URL:            https://netfilter.org/projects/libnftnl/
Source0:        https://netfilter.org/projects/libnftnl/files/libnftnl-%{version}.tar.bz2

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  libmnl-devel
BuildRequires:  maquilinux-macros
Requires:       libmnl
Requires:       maquilinux-macros

%description
libnftnl is a Netfilter library providing interface to the nf_tables
subsystem. It provides a low-level API for interacting with nftables.

%prep
%autosetup -n libnftnl-%{version}

%build
%if "%{_target_cpu}" == "i686"
mkdir -p build32
cd build32
CC="gcc -m32" CXX="g++ -m32" \
../configure \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/i386-linux-gnu \
    --disable-static
make %{?_smp_mflags}
cd ..
%else
mkdir -p build
cd build
../configure \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/x86_64-linux-gnu \
    --disable-static
make %{?_smp_mflags}
cd ..
%endif

%install
rm -rf %{buildroot}

%if "%{_target_cpu}" == "i686"
cd build32
make DESTDIR=%{buildroot} install
cd ..
%else
cd build
make DESTDIR=%{buildroot} install
cd ..
%endif

# Remove static libraries and .la files
find %{buildroot} -name '*.la' -delete
find %{buildroot} -name '*.a' -delete

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/libnftnl-files.list

%files -f %{_builddir}/libnftnl-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.3.2-1.m264
- Initial Maqui Linux release with m264 tag