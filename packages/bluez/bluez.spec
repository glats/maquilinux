%global debug_package %{nil}

Name:           bluez
Version:        5.88
Release:        1.m264%{?dist}
Summary:        Bluetooth tools and daemons
License:        GPL-2.0-or-later
URL:            https://www.bluez.org/
Source0:        https://www.kernel.org/pub/linux/bluetooth/bluez-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  dbus-devel
BuildRequires:  glib2-devel
BuildRequires:  libudev-devel
BuildRequires:  alsa-lib-devel
BuildRequires:  maquilinux-macros
Requires:       dbus
Requires:       glib2
Requires:       libudev
Requires:       alsa-lib
Requires:       maquilinux-macros

%description
BlueZ is the official Linux Bluetooth protocol stack. It provides the
bluetoothd daemon and tools for managing Bluetooth devices.

%prep
%autosetup -n bluez-%{version}

%build
%if "%{_target_cpu}" == "i686"
mkdir -p build32
cd build32
CC="gcc -m32" CXX="g++ -m32" \
../configure \
    --prefix=%{_prefix} \
    --sysconfdir=/etc \
    --localstatedir=/var \
    --libdir=/usr/lib/i386-linux-gnu \
    --libexecdir=/usr/lib/i386-linux-gnu/bluetooth \
    --disable-static \
    --disable-systemd \
    --disable-manpages \
    --disable-cups \
    --disable-obex \
    --enable-library \
    --enable-tools \
    --enable-mesh \
    --enable-midi
make %{?_smp_mflags}
cd ..
%else
mkdir -p build
cd build
../configure \
    --prefix=%{_prefix} \
    --sysconfdir=/etc \
    --localstatedir=/var \
    --libdir=/usr/lib/x86_64-linux-gnu \
    --libexecdir=/usr/lib/x86_64-linux-gnu/bluetooth \
    --disable-static \
    --disable-systemd \
    --disable-manpages \
    --disable-cups \
    --disable-obex \
    --enable-library \
    --enable-tools \
    --enable-mesh \
    --enable-midi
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

# Remove systemd units
rm -rf %{buildroot}/usr/lib/systemd

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | awk '
    $0 ~ "^/etc/"            { print "%%config(noreplace) " $0; next }
                             { print }
' > %{_builddir}/bluez-files.list

%files -f %{_builddir}/bluez-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 5.88-1.m264
- Initial Maqui Linux release with m264 tag
- Built without systemd, manpages, cups, obex