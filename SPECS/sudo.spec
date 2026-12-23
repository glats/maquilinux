%global source0_sha256 4a38a1ab3adb1199257edc2a7c4a2bd714665eb605b04368843b06dada2cfcfb
%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           sudo
Version:        1.9.17p2
Release:        2.m264%{?dist}
Summary:        Run commands as another user
ExclusiveArch:  x86_64

License:        ISC AND BSD-3-Clause
URL:            https://www.sudo.ws/
Source0:        https://www.sudo.ws/dist/sudo-%{version}.tar.gz
Source1:        sudoers-10-wheel

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  libxcrypt-devel
BuildRequires:  zlib-devel
BuildRequires:  linux-pam-devel
Requires:       libxcrypt
Requires:       zlib
Requires:       linux-pam

%description
sudo lets a permitted user run a command as root or another user, as
defined in /etc/sudoers. This build has PAM support and authenticates
against the local passwd and shadow databases. Members of the wheel group
may run any command through /etc/sudoers.d/10-wheel.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%autosetup -n sudo-%{version}

%build
./configure \
    --prefix=%{_prefix} \
    --sysconfdir=%{_sysconfdir} \
    --libexecdir=%{_prefix}/lib \
    --with-rundir=/run/sudo \
    --with-vardir=/var/lib/sudo \
    --with-pam \
    --disable-nls
make %{?_smp_mflags}

%install
rm -rf %{buildroot}
make DESTDIR=%{buildroot} install INSTALL_OWNER=

rm -f %{buildroot}%{_prefix}/lib/sudo/*.la
rm -rf %{buildroot}%{_prefix}/lib/tmpfiles.d
install -d -m 0711 %{buildroot}/var/lib/sudo

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | awk '
    $0 == "/usr/bin/sudo"  { print "%%attr(4111,root,root) " $0; next }
    $0 == "/etc/sudoers"   { print "%%config(noreplace) %%attr(0440,root,root) " $0; next }
    $0 ~ "^/etc/"          { print "%%config(noreplace) " $0; next }
                           { print }
' > %{_builddir}/sudo-files.list

install -d -m 0750 %{buildroot}%{_sysconfdir}/sudoers.d
install -m 0440 %{SOURCE1} %{buildroot}%{_sysconfdir}/sudoers.d/10-wheel

%files -f %{_builddir}/sudo-files.list
%defattr(-,root,root,-)
%dir %attr(0750,root,root) %{_sysconfdir}/sudoers.d
%config(noreplace) %attr(0440,root,root) /etc/sudoers.d/10-wheel
%dir %attr(0711,root,root) /var/lib/sudo

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.9.17p2-2.m264
- Rebuild with PAM support (--with-pam)

* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.9.17p2-1.m264
- Initial Maqui Linux release with m264 tag
- Build without PAM and ship the wheel group rule in /etc/sudoers.d/10-wheel
