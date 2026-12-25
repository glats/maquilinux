%global debug_package %{nil}

Name:           alsa-lib
Version:        1.2.16.1
Release:        1.m264%{?dist}
Summary:        Advanced Linux Sound Architecture library
License:        LGPL-2.1-or-later
URL:            https://www.alsa-project.org/
Source0:        https://www.alsa-project.org/files/pub/lib/alsa-lib-%{version}.tar.bz2

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  maquilinux-macros
Requires:       maquilinux-macros

%description
ALSA library provides audio and MIDI functionality to the Linux
operating system.

%prep
%autosetup -n alsa-lib-%{version}

%build
%if "%{_target_cpu}" == "i686"
mkdir -p build32
cd build32
CC="gcc -m32" CXX="g++ -m32" \
../configure \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/i386-linux-gnu \
    --disable-static \
    --disable-python
make %{?_smp_mflags}
cd ..
%else
mkdir -p build
cd build
../configure \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/x86_64-linux-gnu \
    --disable-static \
    --disable-python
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

rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/alsa-lib-files.list

%files -f %{_builddir}/alsa-lib-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.2.16.1-1.m264
- Initial Maqui Linux release with m264 tag