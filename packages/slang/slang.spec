%global debug_package %{nil}

Name:           slang
Version:        2.3.3
Release:        1.m264%{?dist}
Summary:        S-Lang programming library
License:        GPL-2.0-or-later
URL:            https://www.jedsoft.org/slang/
Source0:        https://www.jedsoft.org/releases/slang/slang-%{version}.tar.bz2

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pcre2-devel
BuildRequires:  zlib-devel
BuildRequires:  maquilinux-macros
Requires:       pcre2
Requires:       zlib
Requires:       maquilinux-macros

%description
S-Lang is a multi-platform programmer's library that provides
routines for displaying and managing text on a terminal, for
keyboard input, and for other functions useful for interactive
applications.

%prep
%autosetup -n slang-%{version}

%build
%if "%{_target_cpu}" == "i686"
mkdir -p build32
cd build32
CC="gcc -m32" CXX="g++ -m32" \
../configure \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/i386-linux-gnu \
    --sysconfdir=/etc \
    --disable-static \
    --with-readline=gnu
make %{?_smp_mflags}
cd ..
%else
mkdir -p build
cd build
../configure \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/x86_64-linux-gnu \
    --sysconfdir=/etc \
    --disable-static \
    --with-readline=gnu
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
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/slang-files.list

%files -f %{_builddir}/slang-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2.3.3-1.m264
- Initial Maqui Linux release with m264 tag