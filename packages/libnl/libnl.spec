%global debug_package %{nil}

Name:           libnl
Version:        3.12.0
Release:        1.m264%{?dist}
Summary:        NetLink protocol library suite
License:        LGPL-2.1-or-later
URL:            https://github.com/thom311/libnl
Source0:        https://github.com/thom311/libnl/releases/download/libnl%{version}/libnl-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  bison
BuildRequires:  flex
BuildRequires:  maquilinux-macros
Requires:       maquilinux-macros

%description
libnl is a collection of libraries providing APIs to Netlink protocol
based Linux kernel interfaces.

%prep
%autosetup -n libnl-%{version}

%build
%if "%{_target_cpu}" == "i686"
mkdir -p build32
cd build32
CC="gcc -m32" CXX="g++ -m32" \
../configure \
    --prefix=%{_prefix} \
    --sysconfdir=/etc \
    --libdir=/usr/lib/i386-linux-gnu \
    --disable-static \
    --disable-cli
make %{?_smp_mflags}
cd ..
%else
mkdir -p build
cd build
../configure \
    --prefix=%{_prefix} \
    --sysconfdir=/etc \
    --libdir=/usr/lib/x86_64-linux-gnu \
    --disable-static \
    --disable-cli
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
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/libnl-files.list

%files -f %{_builddir}/libnl-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 3.12.0-1.m264
- Initial Maqui Linux release with m264 tag