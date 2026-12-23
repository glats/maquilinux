%global source0_sha256 1d8a444a223cc5464240777346e125de51d8e6abf0b8bac742ac84609167dc87
%global debug_package %{nil}

Name:           libtasn1
Version:        4.21.0
Release:        1.m264%{?dist}
Summary:        ASN.1 library
License:        GPL-3.0-or-later AND LGPL-2.1-or-later
URL:            https://www.gnu.org/software/libtasn1/
Source0:        https://ftp.gnu.org/gnu/libtasn1/libtasn1-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  maquilinux-macros
Requires:       maquilinux-macros
Provides:       libtasn1-devel = %{version}-%{release}

%description
GNU Libtasn1 is a library for ASN.1 (Abstract Syntax Notation One)
parsing and structures management.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%autosetup -n libtasn1-%{version}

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
rm -f %{buildroot}%{_infodir}/dir

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | sed -E 's#^(/usr/share/(man|info)/.*)$#\1*#' > %{_builddir}/libtasn1-files.list

%files -f %{_builddir}/libtasn1-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 4.21.0-1.m264
- Initial Maqui Linux release with m264 tag