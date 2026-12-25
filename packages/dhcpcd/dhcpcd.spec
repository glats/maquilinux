# SPECS/dhcpcd.spec
%define debug_package %{nil}

Name:           dhcpcd
Version:        10.0.6
Release:        3.m264%{?dist}
Summary:        DHCP client daemon
License:        BSD-2-Clause
URL:            https://github.com/NetworkConfiguration/dhcpcd
Source0:        https://github.com/NetworkConfiguration/dhcpcd/releases/download/v%{version}/dhcpcd-%{version}.tar.xz
Source1:        dhcpcd.initd
Source2:        dhcpcd.confd
Obsoletes:      dhcpcd < 10.0.6-2
BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  openssl-devel
BuildRequires: udev
BuildRequires:  maquilinux-macros
Requires:       openrc
Requires(pre):  shadow

%description
dhcpcd is a POSIX compliant DHCP client that implements the DHCP client
part of the interaction between a host and a network. It is the daemon
used on Maqui Linux for dynamic IP address configuration on network interfaces.

%prep
%autosetup -p1

%build
# dhcpcd uses a custom configure script (NOT autoconf), so we call
# ./configure directly instead of the %configure macro.
./configure \
    --prefix=/usr \
    --sysconfdir=/etc \
    --libexecdir=/usr/lib/dhcpcd \
    --localstatedir=/var/lib/dhcpcd \
    --privsepuser=dhcpcd \
    --dbdir=/var/lib/dhcpcd \
    --runstatedir=/run
%make_build

%install
%make_install

install -D -m 0755 %{SOURCE1} %{buildroot}/etc/init.d/dhcpcd
install -D -m 0644 %{SOURCE2} %{buildroot}/etc/conf.d/dhcpcd
install -D -m 0644 README.md %{buildroot}/usr/share/doc/dhcpcd-%{version}/README.md
install -D -m 0644 LICENSE %{buildroot}/usr/share/licenses/dhcpcd-%{version}/LICENSE

# The init script tracks the daemon through this pidfile.
test "$(%{buildroot}/usr/sbin/dhcpcd --printpidfile)" = /run/dhcpcd/pid

%pre
getent passwd dhcpcd >/dev/null || useradd -r -s /usr/sbin/nologin dhcpcd

# The dhcpcd service is enabled by maquilinux-release, which owns the
# first-install enable. This package only owns the erase and upgrade
# side of the service lifecycle.
%preun
%maqui_service_disable dhcpcd

%postun
%maqui_service_restart dhcpcd

%files
%attr(0755, root, root) %dir /var/lib/dhcpcd
%config(noreplace) /etc/conf.d/dhcpcd
%config(noreplace) /etc/dhcpcd.conf
/etc/init.d/dhcpcd
/usr/lib/dhcpcd/
/usr/sbin/dhcpcd
/usr/share/dhcpcd/hooks/
%attr(0755, root, root) %dir /usr/share/doc/dhcpcd-%{version}
/usr/share/doc/dhcpcd-%{version}/README.md
%attr(0755, root, root) %dir /usr/share/licenses/dhcpcd-%{version}
/usr/share/licenses/dhcpcd-%{version}/LICENSE
/usr/share/man/man5/dhcpcd.conf.5.gz
/usr/share/man/man8/dhcpcd-run-hooks.8.gz
/usr/share/man/man8/dhcpcd.8.gz

%changelog
* Mon Dec 14 2026 Maqui Linux <info@maquilinux.org> - 10.0.6-3.m264
- Ship the OpenRC init script and conf.d file as package sources. The init script tracks /run/dhcpcd/pid, the pidfile dhcpcd reports with --printpidfile, so OpenRC keeps track of the daemon, and the build fails if the two ever differ.
- Install the helper scripts under /usr/lib/dhcpcd, where the manifest expects them.
- Install the README and LICENSE that the manifest already listed directories for.
- Require shadow before the scriptlet that runs useradd.

* Thu Nov 12 2026 Maqui Linux <info@maquilinux.org> - 10.0.6-2.m264
- Manage the dhcpcd service through the %maqui_service_* macros.

* Mon May 04 2026 Maqui Linux <info@maquilinux.org> - 10.0.6-1.m264
- Initial Maqui Linux release with m264 tag