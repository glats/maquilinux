%global debug_package %{nil}

Name:           alsa-utils
Version:        1.2.16
Release:        1.m264%{?dist}
Summary:        Advanced Linux Sound Architecture utilities
License:        GPL-2.0-or-later
URL:            https://www.alsa-project.org/
Source0:        https://www.alsa-project.org/files/pub/utils/alsa-utils-%{version}.tar.bz2

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  alsa-lib-devel
BuildRequires:  libsamplerate-devel
BuildRequires:  ncurses-devel
BuildRequires:  maquilinux-macros
Requires:       alsa-lib
Requires:       libsamplerate
Requires:       ncurses
Requires:       maquilinux-macros

%description
ALSA utilities provides a set of tools for controlling and testing
ALSA drivers and devices.

%prep
%autosetup -n alsa-utils-%{version}

%build
%if "%{_target_cpu}" == "i686"
mkdir -p build32
cd build32
CC="gcc -m32" CXX="g++ -m32" \
../configure \
    --prefix=%{_prefix} \
    --sysconfdir=/etc \
    --disable-static \
    --disable-bat \
    --with-udev-rules-dir=/usr/lib/udev/rules.d
make %{?_smp_mflags}
cd ..
%else
mkdir -p build
cd build
../configure \
    --prefix=%{_prefix} \
    --sysconfdir=/etc \
    --disable-static \
    --disable-bat \
    --with-udev-rules-dir=/usr/lib/udev/rules.d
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

# Remove bat (not needed)
rm -f %{buildroot}/usr/bin/bat

# Default asound.state
install -d -m 0755 %{buildroot}/var/lib/alsa
touch %{buildroot}/var/lib/alsa/asound.state

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | awk '
    $0 == "/var/lib/alsa/asound.state" { print "%%ghost " $0; next }
    $0 ~ "^/etc/"            { print "%%config(noreplace) " $0; next }
                             { print }
' > %{_builddir}/alsa-utils-files.list

%files -f %{_builddir}/alsa-utils-files.list
%defattr(-,root,root,-)
%ghost %attr(0644,root,root) /var/lib/alsa/asound.state

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.2.16-1.m264
- Initial Maqui Linux release with m264 tag