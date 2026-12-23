%global source0_sha256 9ae44872090cf2f06b3cf9ff147e7f16f309671340763ed2f99248398ae29d5b
%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           openssh
Version:        10.6p2
Release:        4.m264%{?dist}
Summary:        OpenSSH client and server
ExclusiveArch:  x86_64

License:        BSD-3-Clause AND SSH-OpenSSH AND ISC
URL:            https://www.openssh.com/
Source0:        https://cdn.openbsd.org/pub/OpenBSD/OpenSSH/portable/openssh-%{version}.tar.gz
Requires(pre):  shadow
Requires(pre):  maquilinux
Source1:        sshd.initd

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  openssl-devel
BuildRequires:  zlib-devel
BuildRequires:  libxcrypt-devel
BuildRequires:  linux-pam-devel
BuildRequires:  maquilinux-macros
Requires:       openssl
Requires:       zlib
Requires:       libxcrypt
Requires:       linux-pam
Requires:       openrc

%description
OpenSSH is the portable release of the OpenBSD secure shell: the ssh
client and its helpers (scp, sftp, ssh-keygen, ssh-agent) and the sshd
server. This build has PAM support. The sshd OpenRC service generates
its host keys on first start; the installer decides whether to enable it.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%autosetup -n openssh-%{version}

%build
./configure \
    --prefix=%{_prefix} \
    --sysconfdir=/etc/ssh \
    --libexecdir=%{_prefix}/lib/openssh \
    --with-privsep-path=/var/empty/sshd \
    --with-privsep-user=sshd \
    --with-pid-dir=/run \
    --with-mantype=man \
    --with-pam
make %{?_smp_mflags}

%install
rm -rf %{buildroot}
make DESTDIR=%{buildroot} install-nokeys

install -d -m 0711 %{buildroot}/var/empty/sshd
install -D -m 0755 %{SOURCE1} %{buildroot}/etc/init.d/sshd

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | awk '
    $0 == "/etc/init.d/sshd" { print; next }
    $0 ~ "^/etc/"            { print "%%config(noreplace) " $0; next }
                             { print }
' > %{_builddir}/openssh-files.list

%pre
getent group sshd >/dev/null || groupadd -r sshd
getent passwd sshd >/dev/null || useradd -r -g sshd -d /var/empty/sshd -s /usr/sbin/nologin sshd

%preun
%maqui_service_disable sshd

%postun
%maqui_service_restart sshd

%files -f %{_builddir}/openssh-files.list
%defattr(-,root,root,-)
%dir %attr(0711,root,root) /var/empty/sshd

%changelog
* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - %{version}-4.m264
- Install the accounts database package before the %pre scriptlet adds the service account; installing it later replaced the account

* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - %{version}-3.m264
- Require shadow before the user and group creating %pre scriptlet runs

* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 10.6p2-2.m264
- Rebuild with PAM support (--with-pam)

* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 10.6p2-1.m264
- Initial Maqui Linux release with m264 tag
- Build without PAM; ship an OpenRC sshd service that generates host keys
