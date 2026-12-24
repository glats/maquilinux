%global debug_package %{nil}

Name:           elogind
Version:        257.16
Release:        6.m264%{?dist}
Summary:        The systemd project's logind, extracted to a standalone package
License:        LGPL-2.1-or-later
URL:            https://github.com/elogind/elogind
Source0:        https://github.com/elogind/elogind/archive/refs/tags/v%{version}.tar.gz
Requires(pre):  shadow
Requires(pre):  maquilinux
Source1:        elogind.initd

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconfig
BuildRequires:  dbus-devel
BuildRequires:  libcap-devel
BuildRequires:  linux-pam-devel
BuildRequires:  acl-devel
BuildRequires:  maquilinux-macros
Requires:       dbus
Requires:       libcap
Requires:       linux-pam
Requires:       acl
Requires:       maquilinux-macros

%description
elogind is the systemd project's logind, extracted to a standalone package.
It manages user logins and seats, and provides org.freedesktop.login1
D-Bus interface.

%prep
%autosetup -n elogind-%{version}

%build
%if "%{_target_cpu}" == "i686"
mkdir -p build32
cd build32
CC="gcc -m32" CXX="g++ -m32" \
meson setup .. \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/i386-linux-gnu \
    --libexecdir=/usr/lib/i386-linux-gnu/elogind \
    --sysconfdir=/etc \
    --localstatedir=/var \
    -Dcgroup-controller=openrc \
    -Dpam=true \
    -Daudit=disabled \
    -Dpamlibdir=/usr/lib/i386-linux-gnu/security \
    -Dman=disabled \
    -Dhtml=disabled \
    --buildtype=plain
ninja -v
cd ..
%else
mkdir -p build
cd build
meson setup .. \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/x86_64-linux-gnu \
    --libexecdir=/usr/lib/x86_64-linux-gnu/elogind \
    --sysconfdir=/etc \
    --localstatedir=/var \
    -Dcgroup-controller=openrc \
    -Dpam=true \
    -Daudit=disabled \
    -Dpamlibdir=/usr/lib/x86_64-linux-gnu/security \
    -Dman=disabled \
    -Dhtml=disabled \
    --buildtype=plain
ninja -v
cd ..
%endif

%install
rm -rf %{buildroot}

%if "%{_target_cpu}" == "i686"
cd build32
DESTDIR=%{buildroot} ninja install
cd ..
%else
cd build
DESTDIR=%{buildroot} ninja install
cd ..
%endif

# Remove static libraries
find %{buildroot} -name '*.a' -delete

# Install init script
install -D -m 0755 %{SOURCE1} %{buildroot}/etc/init.d/elogind
%if "%{_target_cpu}" == "i686"
sed -i 's|^command=.*|command="/usr/lib/i386-linux-gnu/elogind/elogind"|' %{buildroot}/etc/init.d/elogind
%else
sed -i 's|^command=.*|command="/usr/lib/x86_64-linux-gnu/elogind/elogind"|' %{buildroot}/etc/init.d/elogind
%endif

# Create required directories
install -d -m 0755 %{buildroot}/run/elogind
install -d -m 0755 %{buildroot}/run/user
install -d -m 0755 %{buildroot}/etc/elogind

# Remove systemd units
rm -rf %{buildroot}/usr/lib/systemd

rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | awk '
    $0 == "/etc/init.d/elogind" { print; next }
    $0 ~ "^/etc/"            { print "%%config(noreplace) " $0; next }
                             { print }
' > %{_builddir}/elogind-files.list

%pre
getent group elogind >/dev/null || groupadd -r elogind
getent passwd elogind >/dev/null || useradd -r -g elogind -d / -s /usr/sbin/nologin elogind

%post
%maqui_service_enable elogind boot

%preun
%maqui_service_disable elogind boot

%postun
%maqui_service_restart elogind

%files -f %{_builddir}/elogind-files.list
%defattr(-,root,root,-)
%dir %attr(0755,root,root) /run/elogind
%dir %attr(0755,root,root) /run/user

%changelog
* Thu Dec 24 2026 Maqui Linux <info@maquilinux.org> - %{version}-6.m264
- Pass only the service name and runlevel to the service-enable macro. The scriptlet argument was consumed as the macro's own name, so the generated scriptlet enabled the service called "1" and elogind was never enabled at boot.

* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - %{version}-5.m264
- Point /etc/init.d/elogind command= at the multilib elogind binary path

* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - %{version}-4.m264
- Install the accounts database package before the %pre scriptlet adds the service account; installing it later replaced the account

* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - %{version}-3.m264
- Require shadow before the user and group creating %pre scriptlet runs

* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 257.16-2.m264
- Build with -Daudit=disabled: Maqui Linux does not ship the audit userspace,
  and libaudit support is an optional elogind feature.

* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 257.16-1.m264
- Initial Maqui Linux release with m264 tag
- Meson option -Dcgroup-controller=openrc
- OpenRC service enabled at boot runlevel