%global debug_package %{nil}

Name:           wpa_supplicant
Version:        2.12.2
Release:        1.m264%{?dist}
Summary:        Utility providing key negotiation for WPA wireless networks
License:        BSD-3-Clause
URL:            https://w1.fi/wpa_supplicant/
Source0:        https://w1.fi/releases/wpa_supplicant-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  libnl3-devel
BuildRequires:  openssl-devel
BuildRequires:  libdbus-devel
BuildRequires:  maquilinux-macros
Requires:       libnl3
Requires:       openssl
Requires:       dbus
Requires:       maquilinux-macros

%description
wpa_supplicant is a WPA Supplicant for Linux, BSD, Mac OS X, and Windows
with support for WPA and WPA2 (IEEE 802.11i / RSN). It is suitable for
both desktop and embedded systems.

%prep
%autosetup -n wpa_supplicant-%{version}

# Copy default config
cp wpa_supplicant/.config .config

# Enable required features
sed -i 's/# CONFIG_DRIVER_NL80211=y/CONFIG_DRIVER_NL80211=y/' .config
sed -i 's/# CONFIG_LIBNL32=y/CONFIG_LIBNL32=y/' .config
sed -i 's/# CONFIG_DBUS=y/CONFIG_DBUS=y/' .config
sed -i 's/# CONFIG_READLINE=y/CONFIG_READLINE=y/' .config
sed -i 's/# CONFIG_WPS=y/CONFIG_WPS=y/' .config
sed -i 's/# CONFIG_WPS_NFC=y/CONFIG_WPS_NFC=y/' .config
sed -i 's/# CONFIG_P2P=y/CONFIG_P2P=y/' .config
sed -i 's/# CONFIG_HS20=y/CONFIG_HS20=y/' .config
sed -i 's/# CONFIG_EAP=y/CONFIG_EAP=y/' .config

%build
make %{?_smp_mflags}

%install
rm -rf %{buildroot}

install -d -m 0755 %{buildroot}/usr/sbin
install -m 0755 wpa_supplicant/wpa_supplicant %{buildroot}/usr/sbin/
install -m 0755 wpa_cli/wpa_cli %{buildroot}/usr/sbin/
install -m 0755 wpa_passphrase/wpa_passphrase %{buildroot}/usr/sbin/

install -d -m 0755 %{buildroot}/usr/share/man/man5
install -m 0644 doc/docbook/wpa_supplicant.conf.5 %{buildroot}/usr/share/man/man5/
install -d -m 0755 %{buildroot}/usr/share/man/man8
install -m 0644 doc/docbook/wpa_supplicant.8 %{buildroot}/usr/share/man/man8/
install -m 0644 doc/docbook/wpa_cli.8 %{buildroot}/usr/share/man/man8/
install -m 0644 doc/docbook/wpa_passphrase.8 %{buildroot}/usr/share/man/man8/

install -d -m 0755 %{buildroot}/etc/wpa_supplicant
cat > %{buildroot}/etc/wpa_supplicant/wpa_supplicant.conf << 'EOF'
ctrl_interface=DIR=/run/wpa_supplicant GROUP=wheel
update_config=1
EOF

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | awk '
    $0 ~ "^/etc/wpa_supplicant/" { print "%%config(noreplace) " $0; next }
                                 { print }
' > %{_builddir}/wpa_supplicant-files.list

%files -f %{_builddir}/wpa_supplicant-files.list
%defattr(-,root,root,-)
%dir %attr(0750,root,wheel) /etc/wpa_supplicant

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2.12.2-1.m264
- Initial Maqui Linux release with m264 tag