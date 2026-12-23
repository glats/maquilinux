%global source0_sha256 a8ab214e01dc3a9b615276905395637f391298c84d77651f0cbf0b1082dd2dd4
%global debug_package %{nil}

Name:           libndp
Version:        1.9
Release:        1.m264%{?dist}
Summary:        Library for Neighbor Discovery Protocol
License:        LGPL-2.1-or-later
URL:            https://libndp.org/
Source0:        https://libndp.org/files/libndp-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  maquilinux-macros
Requires:       maquilinux-macros
Provides:       libndp-devel = %{version}-%{release}

%description
libndp is a library for Neighbor Discovery Protocol (NDP) as defined in
RFC 4861. It provides APIs for sending and receiving NDP messages.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%autosetup -n libndp-%{version}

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
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | sed -E 's#^(/usr/share/(man|info)/.*)$#\1*#' > %{_builddir}/libndp-files.list

%files -f %{_builddir}/libndp-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.9-1.m264
- Initial Maqui Linux release with m264 tag