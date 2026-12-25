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

Name:           libxkbcommon
Version:        1.7.0
Release:        1.m264%{?dist}
Summary:        X Keyboard Common library
License:        MIT
URL:            https://xkbcommon.org/
Source0:        https://xkbcommon.org/download/libxkbcommon-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  xkeyboard-config
BuildRequires:  libxcb-devel
BuildRequires:  libX11-devel
BuildRequires:  wayland-devel
BuildRequires:  wayland-protocols

%if "%{_target_cpu}" == "x86_64"
Provides:       libxkbcommon.so.0()(64bit)
Provides:       libxkbcommon-x11.so.0()(64bit)
%endif

%description
X Keyboard Common (xkbcommon) library for handling keyboard descriptions.

%prep
%setup -q -n libxkbcommon-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Denable-docs=false -Denable-wayland=true -Dxkb-config-root=%{_datadir}/X11/xkb
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Denable-docs=false -Denable-wayland=true -Dxkb-config-root=%{_datadir}/X11/xkb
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
Summary:        Development files for libxkbcommon
Requires:       %{name}%{?_isa} = %{version}-%{release}
Provides:       pkgconfig(xkbcommon) = %{version}
Provides:       pkgconfig(xkbcommon-x11) = %{version}
Provides:       pkgconfig(xkbregistry) = %{version}

%description devel
Headers and libraries for developing against libxkbcommon.

%files devel
%license LICENSE
%{_includedir}/xkbcommon/
%{multilibdir}/libxkbcommon.so
%{multilibdir}/libxkbcommon-x11.so
%{multilibdir}/libxkbregistry.so
%{multilibdir}/pkgconfig/xkbcommon.pc
%{multilibdir}/pkgconfig/xkbcommon-x11.pc
%{multilibdir}/pkgconfig/xkbregistry.pc
%endif

%files
%license LICENSE
%doc README.md
%{_bindir}/xkbcli
%{_libexecdir}/xkbcommon/
%{_datadir}/bash-completion/completions/xkbcli
%{_mandir}/man1/xkbcli*.1*
%{multilibdir}/libxkbcommon.so.0*
%{multilibdir}/libxkbcommon-x11.so.0*
%{multilibdir}/libxkbregistry.so.0*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.7.0-1.m264
- Initial package for Maqui Linux 26.4