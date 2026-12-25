%global source0_sha256 fe89007a8a414ae4790b816b86859e877d3ab135db3c37f06541ff7e85ac344b
%global debug_package %{nil}

Name:           libunistring
Version:        1.5
Release:        1.m264%{?dist}
Summary:        Unicode string library for C
License:        GPL-2.0-or-later OR LGPL-3.0-or-later
URL:            https://www.gnu.org/software/libunistring/
Source0:        https://ftp.gnu.org/gnu/libunistring/libunistring-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  maquilinux-macros
Requires:       maquilinux-macros
Provides:       libunistring-devel = %{version}-%{release}

%description
libunistring is a library providing functions for manipulating Unicode
strings and for manipulating C strings according to the Unicode standard.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%autosetup -n libunistring-%{version}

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
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | sed -E 's#^(/usr/share/(man|info)/.*)$#\1*#' > %{_builddir}/libunistring-files.list

%files -f %{_builddir}/libunistring-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.5-1.m264
- Initial Maqui Linux release with m264 tag