%global debug_package %{nil}

Name:           NetworkManager
Version:        1.60.0
Release:        1.m264%{?dist}
Summary:        Network connection manager
License:        GPL-2.0-or-later AND LGPL-2.1-or-later
URL:            https://networkmanager.dev/
Source0:        https://gitlab.freedesktop.org/NetworkManager/NetworkManager/-/archive/%{version}/NetworkManager-%{version}.tar.gz
Source1:        NetworkManager.initd

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconfig
BuildRequires:  glib2-devel
BuildRequires:  dbus-devel
BuildRequires:  libnl3-devel
BuildRequires:  nss-devel
BuildRequires:  gnutls-devel
BuildRequires:  libndp-devel
BuildRequires:  newt-devel
BuildRequires:  polkit-devel
BuildRequires:  maquilinux-macros
Requires:       glib2
Requires:       dbus
Requires:       libnl3
Requires:       nss
Requires:       gnutls
Requires:       libndp
Requires:       newt
Requires:       polkit
Requires:       maquilinux-macros

%description
NetworkManager is a network connection manager that provides a high-level
API for network configuration. It supports wired, wireless, mobile
broadband, and VPN connections.

%prep
%autosetup -n NetworkManager-%{version}

%build
%if "%{_target_cpu}" == "i686"
mkdir -p build32
cd build32
CC="gcc -m32" CXX="g++ -m32" \
meson setup .. \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/i386-linux-gnu \
    --libexecdir=/usr/lib/i386-linux-gnu/NetworkManager \
    --sysconfdir=/etc \
    --localstatedir=/var \
    -Dsystemd=false \
    -Dsession_tracking=elogind \
    -Dcrypto=gnutls \
    -Dnmtui=true \
    -Dmodem_manager=false \
    -Dovs=false \
    -Dppp=false \
    -Dblue=5 \
    -Dman=false \
    -Ddocs=false \
    --buildtype=plain
ninja -v
cd ..
%else
mkdir -p build
cd build
meson setup .. \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/x86_64-linux-gnu \
    --libexecdir=/usr/lib/x86_64-linux-gnu/NetworkManager \
    --sysconfdir=/etc \
    --localstatedir=/var \
    -Dsystemd=false \
    -Dsession_tracking=elogind \
    -Dcrypto=gnutls \
    -Dnmtui=true \
    -Dmodem_manager=false \
    -Dovs=false \
    -Dppp=false \
    -Dblue=5 \
    -Dman=false \
    -Ddocs=false \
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

# Install init script (installed but NOT enabled by default)
install -D -m 0755 %{SOURCE1} %{buildroot}/etc/init.d/NetworkManager

# Create required directories
install -d -m 0755 %{buildroot}/etc/NetworkManager/system-connections
install -d -m 0755 %{buildroot}/run/NetworkManager

# Remove systemd units
rm -rf %{buildroot}/usr/lib/systemd

# Default configuration
cat > %{buildroot}/etc/NetworkManager/NetworkManager.conf << 'EOF'
[main]
plugins=keyfile
dhcp=internal

[logging]
level=INFO
EOF

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | awk '
    $0 == "/etc/init.d/NetworkManager" { print; next }
    $0 ~ "^/etc/"            { print "%%config(noreplace) " $0; next }
                             { print }
' > %{_builddir}/NetworkManager-files.list

%preun
%maqui_service_disable $1 NetworkManager

%files -f %{_builddir}/NetworkManager-files.list
%defattr(-,root,root,-)
%dir %attr(0700,root,root) /etc/NetworkManager/system-connections
%dir %attr(0755,root,root) /run/NetworkManager

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.60.0-1.m264
- Initial Maqui Linux release with m264 tag
- Meson options -Dsystemd=false -Dsession_tracking=elogind -Dcrypto=gnutls -Dnmtui=true
- OpenRC service installed but not enabled by default