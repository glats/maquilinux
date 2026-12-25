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
Release:        3.m264%{?dist}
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
BuildRequires:  libglvnd-devel
BuildRequires:  libdrm-devel
BuildRequires:  libepoxy-devel
BuildRequires:  elogind
BuildRequires:  libudev-devel

%if "%{_target_cpu}" == "x86_64"
Requires:       xkbcomp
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
    -Ddri2=true \
    -Ddri3=true \
    -Dglamor=true \
    -Dglx=false \
    -Dudev=true \
    -Dsecure-rpc=false \
    -Dipv6=true \
    -Dsystemd_logind=true \
    -Dxkb_dir=%{_datadir}/X11/xkb \
    -Dxkb_output_dir=%{_localstatedir}/lib/xkb
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson \
    -Ddri2=true \
    -Ddri3=true \
    -Dglamor=true \
    -Dglx=false \
    -Dudev=true \
    -Dsecure-rpc=false \
    -Dipv6=true \
    -Dsystemd_logind=true \
    -Dxkb_dir=%{_datadir}/X11/xkb \
    -Dxkb_output_dir=%{_localstatedir}/lib/xkb
%endif
ninja -C %{_meson_builddir} %{?_smp_mflags}

%install
DESTDIR=%{buildroot} ninja -C %{_meson_builddir} install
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
%{multilibdir}/pkgconfig/xorg-server.pc
%endif

%files
%license COPYING
%doc README.md
%{_bindir}/X*
%{_bindir}/gtf
%{_bindir}/Xnest
%{_bindir}/Xvfb
%{_bindir}/Xorg
%{multilibdir}/xorg/
%{_datadir}/X11/
%{_mandir}/man1/X*.1*
%{_mandir}/man1/gtf.1*
%{_mandir}/man4/*.4*
%{_mandir}/man5/*.5*
%{_datadir}/aclocal/xorg-server.m4

%changelog
* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - 21.1.26-3.m264
- Require xkbcomp; the server aborts at startup without it.

* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 21.1.26-2.m264
- Use libglvnd, libdrm and libepoxy instead of mesa-devel, build logind
  support against elogind, and leave GLX off until Mesa is packaged.

* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 21.1.26-1.m264
- Initial package for Maqui Linux 26.4