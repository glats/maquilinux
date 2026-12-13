%global debug_package %{nil}

Name:           elogind
Version:        257.16
Release:        1.m264%{?dist}
Summary:        The systemd project's logind, extracted to a standalone package
License:        LGPL-2.1-or-later
URL:            https://github.com/elogind/elogind
Source0:        https://github.com/elogind/elogind/archive/refs/tags/v%{version}.tar.gz
Source1:        elogind.initd

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconfig
BuildRequires:  dbus-devel
BuildRequires:  libcap-devel
BuildRequires:  linux-pam-devel
BuildRequires:  audit-libs-devel
BuildRequires:  acl-devel
BuildRequires:  maquilinux-macros
Requires:       dbus
Requires:       libcap
Requires:       linux-pam
Requires:       audit-libs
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
    -Dpamlibdir=/usr/lib/i386-linux-gnu/security \
    -Ddbus-policy-dir=/etc/dbus-1/system.d \
    -Dman=false \
    -Ddoc=false \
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
    -Dpamlibdir=/usr/lib/x86_64-linux-gnu/security \
    -Ddbus-policy-dir=/etc/dbus-1/system.d \
    -Dman=false \
    -Ddoc=false \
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

# Create required directories
install -d -m 0755 %{buildroot}/run/elogind
install -d -m 0755 %{buildroot}/run/user
install -d -m 0755 %{buildroot}/etc/elogind

# Remove systemd units
rm -rf %{buildroot}/usr/lib/systemd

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
%maqui_service_enable $1 elogind boot

%preun
%maqui_service_disable $1 elogind boot

%postun
%maqui_service_restart $1 elogind

%files -f %{_builddir}/elogind-files.list
%defattr(-,root,root,-)
%dir %attr(0755,root,root) /run/elogind
%dir %attr(0755,root,root) /run/user

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 257.16-1.m264
- Initial Maqui Linux release with m264 tag
- Meson option -Dcgroup-controller=openrc
- OpenRC service enabled at boot runlevel