%global debug_package %{nil}

Name:           libmnl
Version:        1.0.5
Release:        1.m264%{?dist}
Summary:        Minimalistic Netlink communication library
License:        LGPL-2.1-or-later
URL:            https://netfilter.org/projects/libmnl/
Source0:        https://netfilter.org/projects/libmnl/files/libmnl-%{version}.tar.bz2

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  maquilinux-macros
Requires:       maquilinux-macros

%description
libmnl is a minimalistic user-space library oriented to Netlink developers.
It provides a simple and efficient API for Netlink socket communication.

%prep
%autosetup -n libmnl-%{version}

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
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/libmnl-files.list

%files -f %{_builddir}/libmnl-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.0.5-1.m264
- Initial Maqui Linux release with m264 tag