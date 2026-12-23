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

Name:           at-spi2-atk
Version:        2.38.0
Release:        1.m264%{?dist}
Summary:        AT-SPI2 to ATK bridge
License:        LGPL-2.1-or-later
URL:            https://gitlab.gnome.org/GNOME/at-spi2-atk
Source0:        https://download.gnome.org/sources/at-spi2-atk/2.38/at-spi2-atk-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  at-spi2-core-devel
BuildRequires:  atk-devel
BuildRequires:  glib2-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libatk-bridge-2.0.so.0()(64bit)
%endif

%description
The Assistive Technology Service Provider Interface (AT-SPI) to ATK bridge.

%prep
%setup -q -n at-spi2-atk-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Dtests=false
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Dtests=false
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
Summary:        Development files for at-spi2-atk
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against at-spi2-atk.

%files devel
%license COPYING
%{_includedir}/at-spi2-atk/2.0/
%{multilibdir}/libatk-bridge-2.0.so
%{multilibdir}/pkgconfig/atk-bridge-2.0.pc
%endif

%files
%license COPYING
%{multilibdir}/libatk-bridge-2.0.so.0*
%{multilibdir}/gtk-2.0/modules/libatk-bridge.so
%{multilibdir}/gnome-settings-daemon-3.0/gtk-modules/at-spi2-atk.desktop

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 2.38.0-1.m264
- Initial package for Maqui Linux 26.4
