%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global greeter_libdir %{_prefix}/lib/%{_target_cpu}-linux-gnu

Name:           lightdm-gtk-greeter
Version:        2.0.9
Release:        2.m264%{?dist}
Summary:        GTK+ greeter for LightDM
License:        GPL-3.0-or-later
URL:            https://github.com/Xubuntu/lightdm-gtk-greeter
ExclusiveArch:  x86_64
Source0:        https://github.com/Xubuntu/lightdm-gtk-greeter/releases/download/lightdm-gtk-greeter-%{version}/lightdm-gtk-greeter-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel
BuildRequires:  gtk3-devel
BuildRequires:  libX11-devel
BuildRequires:  lightdm-devel >= 1.19.2

Requires:       at-spi2-core
Requires:       lightdm >= 1.19.2

%description
A GTK+ greeter for LightDM.

%prep
%setup -q -n lightdm-gtk-greeter-%{version}
sed -i 's|^Exec=lightdm-gtk-greeter$|Exec=%{_sbindir}/lightdm-gtk-greeter|' \
    data/lightdm-gtk-greeter.desktop

%build
export PKG_CONFIG_LIBDIR="%{greeter_libdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
./configure --enable-option-checking=fatal \
    --prefix=%{_prefix} \
    --sysconfdir=%{_sysconfdir} \
    --sbindir=%{_sbindir} \
    --disable-maintainer-mode \
    --disable-introspection \
    --disable-libindicator \
    --disable-indicator-services-command \
    --enable-at-spi-command="%{_libexecdir}/at-spi-bus-launcher --launch-immediately"
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install

%files
%license COPYING
%doc AUTHORS NEWS README.md
%{_docdir}/lightdm-gtk-greeter/
%{_sbindir}/lightdm-gtk-greeter
%config(noreplace) %{_sysconfdir}/lightdm/lightdm-gtk-greeter.conf
%{_datadir}/xgreeters/lightdm-gtk-greeter.desktop
%{_datadir}/icons/hicolor/scalable/places/*_badge-symbolic.svg
%{_datadir}/locale/*/LC_MESSAGES/lightdm-gtk-greeter.mo

%changelog
* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 2.0.9-2.m264
- Package the greeter documentation directory upstream installs.

* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 2.0.9-1.m264
- Initial package for Maqui Linux 26.4