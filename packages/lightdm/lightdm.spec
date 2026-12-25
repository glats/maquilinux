%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global lightdm_libdir %{_prefix}/lib/%{_target_cpu}-linux-gnu

Name:           lightdm
Version:        1.32.0
Release:        2.m264%{?dist}
Summary:        Lightweight Display Manager
License:        GPL-3.0-or-later AND LGPL-2.1-or-later
URL:            https://github.com/ubuntu/lightdm
ExclusiveArch:  x86_64
Source0:        https://github.com/ubuntu/lightdm/releases/download/%{version}/lightdm-%{version}.tar.xz
Source1:        lightdm.conf
Source2:        lightdm.initd
Source3:        lightdm.Xsession

BuildRequires:  gcc
BuildRequires:  gcc-c++
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  intltool
BuildRequires:  itstool
BuildRequires:  libxml2
BuildRequires:  glib2-devel
BuildRequires:  gobject-introspection-devel
BuildRequires:  libgcrypt-devel
BuildRequires:  libX11-devel
BuildRequires:  libXdmcp-devel
BuildRequires:  libxcb-devel
BuildRequires:  libxklavier-devel
BuildRequires:  linux-pam-devel

Requires(pre):  glibc
Requires(pre):  shadow
Requires(pre):  maquilinux
Requires:       dbus
Requires:       elogind
Requires:       linux-pam
Requires:       openrc
Requires:       xorg-server
Recommends:     lightdm-gtk-greeter

%description
LightDM is a lightweight, cross-desktop display manager. It uses
various front-ends to draw login interfaces.

%prep
%setup -q -n lightdm-%{version}
sed -i 's/pam_systemd\.so/pam_elogind.so/' data/pam/lightdm data/pam/lightdm-autologin data/pam/lightdm-greeter

%build
export PKG_CONFIG_LIBDIR="%{lightdm_libdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
./configure \
    --prefix=%{_prefix} \
    --sysconfdir=%{_sysconfdir} \
    --localstatedir=/var \
    --sbindir=%{_sbindir} \
    --libdir=%{lightdm_libdir} \
    --libexecdir=%{_libexecdir} \
    --disable-static \
    --disable-tests \
    --disable-liblightdm-qt5 \
    --disable-vala \
    --disable-gtk-doc \
    --disable-libaudit \
    --enable-introspection=yes
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm %{buildroot}%{lightdm_libdir}/liblightdm-gobject-1.la
rm %{buildroot}%{_sysconfdir}/init/lightdm.conf
rm -r %{buildroot}%{_sysconfdir}/apparmor.d
install -D -m 0644 %{SOURCE1} %{buildroot}%{_sysconfdir}/lightdm/lightdm.conf
install -D -m 0755 %{SOURCE2} %{buildroot}%{_sysconfdir}/init.d/lightdm
install -D -m 0755 %{SOURCE3} %{buildroot}%{_sysconfdir}/lightdm/Xsession

%pre
getent group lightdm >/dev/null || groupadd -r lightdm || exit 1
getent passwd lightdm >/dev/null || \
    useradd -r -M -g lightdm -d /var/lib/lightdm -s %{_bindir}/false lightdm

%package devel
Summary:        Development files for lightdm
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against lightdm.

%files devel
%{_includedir}/lightdm-gobject-1/
%{lightdm_libdir}/liblightdm-gobject-1.so
%{lightdm_libdir}/pkgconfig/liblightdm-gobject-1.pc
%{_datadir}/gir-1.0/LightDM-1.gir

%files
%license COPYING.GPL3 COPYING.LGPL2 COPYING.LGPL3
%doc NEWS README.md
%dir %{_sysconfdir}/lightdm
%config(noreplace) %{_sysconfdir}/lightdm/*.conf
%config(noreplace) %{_sysconfdir}/pam.d/lightdm*
%{_sysconfdir}/init.d/lightdm
%{_sysconfdir}/lightdm/Xsession
%{_sbindir}/lightdm
%{_bindir}/dm-tool
%{_libexecdir}/lightdm-guest-session
%{lightdm_libdir}/liblightdm-gobject-1.so.*
%{lightdm_libdir}/girepository-1.0/LightDM-1.typelib
%{_datadir}/accountsservice/interfaces/org.freedesktop.DisplayManager.AccountsService.xml
%{_datadir}/dbus-1/interfaces/org.freedesktop.DisplayManager.AccountsService.xml
%{_datadir}/dbus-1/system.d/org.freedesktop.DisplayManager.conf
%{_datadir}/polkit-1/actions/org.freedesktop.DisplayManager.AccountsService.policy
%{_datadir}/bash-completion/completions/dm-tool
%{_datadir}/bash-completion/completions/lightdm
%{_datadir}/help/C/lightdm/
%{_datadir}/gtk-doc/html/lightdm-gobject-1/
%{_datadir}/locale/*/LC_MESSAGES/lightdm.mo
%{_mandir}/man1/dm-tool.1*
%{_mandir}/man1/lightdm.1*

%changelog
* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - %{version}-2.m264
- Install the accounts database package before the %pre scriptlet adds the service account; installing it later replaced the account

* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 1.32.0-1.m264
- Initial package for Maqui Linux 26.4