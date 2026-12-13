%global debug_package %{nil}

Name:           newt
Version:        0.52.25
Release:        1.m264%{?dist}
Summary:        Library for text mode user interfaces
License:        LGPL-2.0-or-later
URL:            https://pagure.io/newt
Source0:        https://releases.pagure.org/newt/newt-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  slang-devel
BuildRequires:  popt-devel
BuildRequires:  gpm-devel
BuildRequires:  maquilinux-macros
Requires:       slang
Requires:       popt
Requires:       gpm
Requires:       maquilinux-macros

%description
Newt is a programming library for color text mode, widget based user
interfaces. It can be used to add stacked windows, entry widgets,
checkboxes, radio buttons, labels, plain text fields, scrollbars,
etc. to text mode user interfaces.

%prep
%autosetup -n newt-%{version}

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
    --with-gpm-support \
    --with-slang-includes=%{_includedir} \
    --with-slang-libs=/usr/lib/i386-linux-gnu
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
    --with-gpm-support \
    --with-slang-includes=%{_includedir} \
    --with-slang-libs=/usr/lib/x86_64-linux-gnu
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

# Remove python bindings
rm -rf %{buildroot}/usr/lib/python*

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/newt-files.list

%files -f %{_builddir}/newt-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 0.52.25-1.m264
- Initial Maqui Linux release with m264 tag