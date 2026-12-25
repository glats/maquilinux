%global source0_sha256 a84704487ea3afe1485c47fb2ab598b8f779f540ae0dcbf0a1c5f85e64a7e253

%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir %{_prefix}/lib/%{_target_cpu}-linux-gnu

Name:           network-manager-applet
Version:        1.36.0
Release:        1.m264%{?dist}
Summary:        NetworkManager tray applet and connection editor
License:        GPL-2.0-or-later
URL:            https://gitlab.gnome.org/GNOME/network-manager-applet
ExclusiveArch:  x86_64
Source0:        https://download.gnome.org/sources/network-manager-applet/1.36/network-manager-applet-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel >= 2.40
BuildRequires:  gtk3-devel
BuildRequires:  NetworkManager-devel
BuildRequires:  libnma-devel >= 1.8.27
BuildRequires:  libsecret-devel >= 0.18

Requires:       NetworkManager
Requires:       libnma

%description
network-manager-applet provides nm-applet, the NetworkManager notification
area applet, and nm-connection-editor for managing network connections.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n network-manager-applet-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
meson setup build \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --libexecdir=%{_prefix}/libexec \
    --sysconfdir=%{_sysconfdir} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Dappindicator=no \
    -Dwwan=false \
    -Dselinux=false \
    -Dteam=false
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/network-manager-applet-files.list
test -s %{_builddir}/network-manager-applet-files.list

%files -f %{_builddir}/network-manager-applet-files.list
%license COPYING
%doc NEWS AUTHORS

%changelog
* Tue Dec 22 2026 Maqui Linux <info@maquilinux.org> - 1.36.0-1.m264
- Initial package for Maqui Linux 26.4
