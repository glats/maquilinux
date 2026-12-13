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

Name:           xorg-server
Version:        21.1.26
Release:        1.m264%{?dist}
Summary:        X.Org X Server
License:        MIT
URL:            https://xorg.freedesktop.org/
Source0:        https://xorg.freedesktop.org/archive/individual/xserver/xorg-server-%{version}.tar.gz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  xorgproto
BuildRequires:  libxcb-devel
BuildRequires:  libX11-devel
BuildRequires:  libXext-devel
BuildRequires:  libXfixes-devel
BuildRequires:  libXdamage-devel
BuildRequires:  libXrender-devel
BuildRequires:  libXi-devel
BuildRequires:  libXtst-devel
BuildRequires:  libXfont2-devel
BuildRequires:  libpciaccess-devel
BuildRequires:  pixman-devel
BuildRequires:  mesa-devel
BuildRequires:  libglvnd-devel
BuildRequires:  systemd-devel
BuildRequires:  libudev-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       xserver-abi(videodrv-25.2) = 25.2
Provides:       xserver-abi(xinput-24.4) = 24.4
Provides:       xserver-abi(extension-10.0) = 10.0
%endif

%description
X.Org X Server.

%prep
%setup -q -n xorg-server-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson \
    -Dipv6=true \
    -Ddri1=false \
    -Ddri2=true \
    -Ddri3=true \
    -Dglamor=true \
    -Dglx=dri \
    -Dxwayland=false \
    -Dxwayland-eglstream=false \
    -Dudev=true \
    -Dsystemd-logind=true \
    -Dsuid-wrapper=true \
    -Dxkb-dir=%{_datadir}/X11/xkb \
    -Dxkb-output=%{_localstatedir}/lib/xkb \
    -Ddocs=false \
    -Ddeveloper-docs=false
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson \
    -Dipv6=true \
    -Ddri1=false \
    -Ddri2=true \
    -Ddri3=true \
    -Dglamor=true \
    -Dglx=dri \
    -Dxwayland=false \
    -Dxwayland-eglstream=false \
    -Dudev=true \
    -Dsystemd-logind=true \
    -Dsuid-wrapper=true \
    -Dxkb-dir=%{_datadir}/X11/xkb \
    -Dxkb-output=%{_localstatedir}/lib/xkb \
    -Ddocs=false \
    -Ddeveloper-docs=false
%endif
%meson_build

%install
%meson_install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{_sbindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
rm -rf %{buildroot}%{_datadir}/X11
rm -rf %{buildroot}%{_libdir}/xorg
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for xorg-server
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against xorg-server.

%files devel
%license COPYING
%{_includedir}/xorg/
%{_datadir}/pkgconfig/xorg-server.pc
%{_datadir}/pkgconfig/xorg-server-xwayland.pc
%endif

%files
%license COPYING
%doc README.md
%{_bindir}/X*
%{_libdir}/xorg/
%{_datadir}/X11/
%{_mandir}/man1/X*.1*
%{_localstatedir}/lib/xkb/
%{_sysconfdir}/X11/

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 21.1.26-1.m264
- Initial package for Maqui Linux 26.4