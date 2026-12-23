%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%if "%{_target_cpu}" == "i686"
%global multilibdir /usr/lib/i386-linux-gnu
%global enable_devel 0
%else
%global multilibdir /usr/lib/x86_64-linux-gnu
%global enable_devel 1
%endif

Name:           at-spi2-core
Version:        2.38.0
Release:        1.m264%{?dist}
Summary:        Assistive Technology Service Provider Interface
License:        LGPL-2.1-or-later
URL:            https://gitlab.gnome.org/GNOME/at-spi2-core
Source0:        https://download.gnome.org/sources/at-spi2-core/2.38/at-spi2-core-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  glib2-devel
BuildRequires:  libxml2-devel
BuildRequires:  dbus
BuildRequires:  libXtst

%if "%{_target_cpu}" == "x86_64"
Provides:       libatspi.so.0()(64bit)
%endif

%description
The Assistive Technology Service Provider Interface (AT-SPI) provides a D-Bus based accessibility framework.

%prep
%setup -q -n at-spi2-core-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddocs=false -Dintrospection=no -Dx11=yes
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddocs=false -Dintrospection=no -Dx11=yes
%endif
%meson_build

%install
%meson_install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for at-spi2-core
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against at-spi2-core.

%files devel
%license COPYING
%{_includedir}/at-spi-2.0/
%{multilibdir}/libatspi.so
%{multilibdir}/pkgconfig/atspi-2.pc
%endif

%files
%license COPYING
%{multilibdir}/libatspi.so.0*
%{_datadir}/dbus-1/accessibility-services/org.a11y.atspi.Registry.service
%{_datadir}/dbus-1/services/org.a11y.Bus.service
%{_libexecdir}/at-spi-bus-launcher
%{_libexecdir}/at-spi2-registryd
%{_datadir}/defaults/at-spi2/accessibility.conf
%{_datadir}/locale/*/LC_MESSAGES/at-spi2-core.mo
%config(noreplace) %{_sysconfdir}/xdg/autostart/at-spi-dbus-bus.desktop
%{_prefix}/lib/systemd/user/at-spi-dbus-bus.service

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 2.38.0-1.m264
- Initial package for Maqui Linux 26.4
