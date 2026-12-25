%global debug_package %{nil}
%global __requires_exclude ^/sbin/openrc-run$
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%if "%{_target_cpu}" == "i686"
%global multilibdir /usr/lib/i386-linux-gnu
%global enable_devel 0
%else
%global multilibdir /usr/lib/x86_64-linux-gnu
%global enable_devel 1
%endif

Name:           dbus
Version:        1.16.6
Release:        7.m264%{?dist}
Summary:        D-Bus message bus system
License:        GPL-2.0-or-later AND AFL-2.1
URL:            https://dbus.freedesktop.org/
Source0:        https://dbus.freedesktop.org/releases/dbus/dbus-%{version}.tar.xz
Requires(pre):  shadow
Requires(pre):  maquilinux
Source1:        dbus.initd

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  expat-devel
BuildRequires:  libcap-devel
BuildRequires:  maquilinux-macros
Requires:       expat
Requires:       libcap
Requires:       maquilinux-macros
Provides:       user(dbus)
Provides:       group(dbus)
Requires:       openrc

%description
D-Bus is a message bus system, a simple way for applications to talk to
one another. This package provides the system message bus daemon and
libraries for applications to use D-Bus.

%prep
%autosetup -n dbus-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddoxygen_docs=disabled -Dxml_docs=disabled -Duser_session=true -Dsystem_pid_file=/run/dbus/pid -Dsystem_socket=/run/dbus/system_bus_socket -Ddbus_user=dbus
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddoxygen_docs=disabled -Dxml_docs=disabled -Duser_session=true -Dsystem_pid_file=/run/dbus/pid -Dsystem_socket=/run/dbus/system_bus_socket -Ddbus_user=dbus
%endif
%meson_build
%install
%if "%{_target_cpu}" == "i686"
%meson_install
cd ..
%else
%meson_install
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

rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | awk '
    $0 == "/usr/libexec/dbus-daemon-launch-helper" { print "%%attr(04750,root,dbus) " $0; next }
    $0 == "/etc/init.d/dbus" { print; next }
    $0 ~ "^/etc/"            { print "%%config(noreplace) " $0; next }
                             { print }
' > %{_builddir}/dbus-files.list

%pre
getent group dbus >/dev/null || groupadd -r dbus
getent passwd dbus >/dev/null || useradd -r -g dbus -d / -s /usr/sbin/nologin dbus

%post
%maqui_service_enable dbus

%preun
%maqui_service_disable dbus

%postun
%maqui_service_restart dbus

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for dbus
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against dbus.

%files devel
%{_includedir}/dbus-1.0/
%{multilibdir}/dbus-1.0/
%{multilibdir}/libdbus-1.so
%{multilibdir}/pkgconfig/dbus-1.pc
%endif

%files -f %{_builddir}/dbus-files.list
%defattr(-,root,root,-)
%dir %attr(0755,dbus,dbus) /run/dbus
%dir %attr(0755,dbus,dbus) /var/lib/dbus

%changelog
* Thu Dec 24 2026 Maqui Linux <info@maquilinux.org> - %{version}-7.m264
- Pass only the service name to the service-enable macro. The scriptlet argument was consumed as the macro's own name, so the generated scriptlet enabled the service called "1" and the bus was never enabled.

* Thu Dec 24 2026 Maqui Linux <info@maquilinux.org> - %{version}-6.m264
- Own /var/lib/dbus, which meson creates as an empty directory that a file-only manifest drops. Without it dbus-uuidgen cannot write the machine ID and Calamares machineid failed at 14/29.

* Thu Dec 24 2026 Maqui Linux <info@maquilinux.org> - %{version}-5.m264
- Install dbus-daemon-launch-helper as 04750 root:dbus. The setuid-root mode from the build tree left the helper unreadable to the dbus group, so the bus could not activate services.

* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - %{version}-4.m264
- Run dbus-daemon in the background under OpenRC; the foreground daemon kept the service from ever finishing starting

* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - %{version}-3.m264
- Install the accounts database package before the %pre scriptlet adds the service account; installing it later replaced the account

* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - %{version}-2.m264
- Require shadow before the user and group creating %pre scriptlet runs

* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.16.6-1.m264
- Initial Maqui Linux release with m264 tag
- OpenRC service enabled at default runlevel