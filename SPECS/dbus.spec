%global debug_package %{nil}

Name:           dbus
Version:        1.16.6
Release:        1.m264%{?dist}
Summary:        D-Bus message bus system
License:        GPL-2.0-or-later AND AFL-2.1
URL:            https://dbus.freedesktop.org/
Source0:        https://dbus.freedesktop.org/releases/dbus/dbus-%{version}.tar.xz
Source1:        dbus.initd

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  expat-devel
BuildRequires:  libcap-devel
BuildRequires:  maquilinux-macros
Requires:       expat
Requires:       libcap
Requires:       maquilinux-macros

%description
D-Bus is a message bus system, a simple way for applications to talk to
one another. This package provides the system message bus daemon and
libraries for applications to use D-Bus.

%prep
%autosetup -n dbus-%{version}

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
    --disable-static \
    --disable-doxygen-docs \
    --disable-xml-docs \
    --enable-user-session \
    --with-system-pid-file=/run/dbus/pid \
    --with-system-socket=/run/dbus/system_bus_socket \
    --with-dbus-user=dbus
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
    --disable-static \
    --disable-doxygen-docs \
    --disable-xml-docs \
    --enable-user-session \
    --with-system-pid-file=/run/dbus/pid \
    --with-system-socket=/run/dbus/system_bus_socket \
    --with-dbus-user=dbus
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

# Install init script
install -D -m 0755 %{SOURCE1} %{buildroot}/etc/init.d/dbus

# Create required directories
install -d -m 0755 %{buildroot}/run/dbus
install -d -m 0755 %{buildroot}/etc/dbus-1/system.d
install -d -m 0755 %{buildroot}/etc/dbus-1/session.d

# Remove systemd units
rm -rf %{buildroot}/usr/lib/systemd

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | awk '
    $0 == "/etc/init.d/dbus" { print; next }
    $0 ~ "^/etc/"            { print "%%config(noreplace) " $0; next }
                             { print }
' > %{_builddir}/dbus-files.list

%pre
getent group dbus >/dev/null || groupadd -r dbus
getent passwd dbus >/dev/null || useradd -r -g dbus -d / -s /usr/sbin/nologin dbus

%post
%maqui_service_enable $1 dbus

%preun
%maqui_service_disable $1 dbus

%postun
%maqui_service_restart $1 dbus

%files -f %{_builddir}/dbus-files.list
%defattr(-,root,root,-)
%dir %attr(0755,dbus,dbus) /run/dbus

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.16.6-1.m264
- Initial Maqui Linux release with m264 tag
- OpenRC service enabled at default runlevel