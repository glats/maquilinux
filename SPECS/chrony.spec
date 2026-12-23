%global source0_sha256 4924c6f530105bcd5b9e9e33c48a2ae1bfd889222c8480bc41601110efc864d0
%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           chrony
Version:        4.9
Release:        3.m264%{?dist}
Summary:        NTP client and server
ExclusiveArch:  x86_64

License:        GPL-2.0-only
URL:            https://chrony-project.org/
Source0:        https://chrony-project.org/releases/chrony-%{version}.tar.gz
Requires(pre):  shadow
Requires(pre):  maquilinux
Source1:        chronyd.initd
Source2:        chrony.sysusers

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  libcap-devel
BuildRequires:  nettle-devel
BuildRequires:  maquilinux-macros
Requires:       libcap
Requires:       nettle
Requires:       openrc

%description
chrony keeps the system clock synchronised with NTP servers. It ships the
chronyd daemon and the chronyc control tool. The default configuration
polls pool.ntp.org. The installer decides whether to enable the chronyd
OpenRC service.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%autosetup -n chrony-%{version}

%build
./configure \
    --prefix=%{_prefix} \
    --sysconfdir=%{_sysconfdir} \
    --with-user=chrony \
    --chronyrundir=/run/chrony \
    --chronyvardir=/var/lib/chrony \
    --disable-nts \
    --disable-readline \
    --without-editline \
    --without-gnutls \
    --without-nss \
    --without-tomcrypt
make %{?_smp_mflags}

%install
rm -rf %{buildroot}
make DESTDIR=%{buildroot} install

install -d -m 0755 %{buildroot}%{_sysconfdir}
cat > %{buildroot}%{_sysconfdir}/chrony.conf <<'EOF'
pool pool.ntp.org iburst
driftfile /var/lib/chrony/drift
makestep 1.0 3
rtcsync
EOF

install -D -m 0755 %{SOURCE1} %{buildroot}%{_sysconfdir}/init.d/chronyd
install -D -m 0644 %{SOURCE2} %{buildroot}%{_sysusersdir}/chrony.conf
install -d -m 0750 %{buildroot}/var/lib/chrony

%pre
getent group chrony >/dev/null || groupadd -r chrony
getent passwd chrony >/dev/null || useradd -r -g chrony -d /var/lib/chrony -s /usr/sbin/nologin chrony

%preun
%maqui_service_disable chronyd

%postun
%maqui_service_restart chronyd

%files
%defattr(-,root,root,-)
%{_bindir}/chronyc
%{_sbindir}/chronyd
%{_mandir}/man1/chronyc.1*
%{_mandir}/man5/chrony.conf.5*
%{_mandir}/man8/chronyd.8*
%config(noreplace) /etc/chrony.conf
/etc/init.d/chronyd
%{_sysusersdir}/chrony.conf
%dir %attr(0750,chrony,chrony) /var/lib/chrony

%changelog
* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - %{version}-3.m264
- Install the accounts database package before the %pre scriptlet adds the service account; installing it later replaced the account

* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - %{version}-2.m264
- Require shadow before the user and group creating %pre scriptlet runs

* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 4.9-1.m264
- Initial Maqui Linux release with m264 tag
- Ship an OpenRC chronyd service and a default configuration that polls pool.ntp.org
- Ship sysusers.d/chrony.conf so the chrony user and group provides satisfy the /var/lib/chrony ownership requirements
- Use /usr/sbin/openrc-run as the chronyd service interpreter
