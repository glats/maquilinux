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

Name:           libxcb
Version:        1.17.0
Release:        2.m264%{?dist}
Summary:        X C Binding library
License:        MIT
URL:            https://xcb.freedesktop.org/
Source0:        https://xorg.freedesktop.org/archive/individual/xcb/libxcb-%{version}.tar.gz

BuildRequires:  pkgconf
BuildRequires:  xorgproto
BuildRequires:  xcb-proto
BuildRequires:  libXau-devel
BuildRequires:  libXdmcp-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libxcb.so.1()(64bit)
Provides:       libxcb-composite.so.0()(64bit)
Provides:       libxcb-damage.so.0()(64bit)
Provides:       libxcb-dpms.so.0()(64bit)
Provides:       libxcb-dri2.so.0()(64bit)
Provides:       libxcb-dri3.so.0()(64bit)
Provides:       libxcb-glx.so.0()(64bit)
Provides:       libxcb-present.so.0()(64bit)
Provides:       libxcb-randr.so.0()(64bit)
Provides:       libxcb-record.so.0()(64bit)
Provides:       libxcb-render.so.0()(64bit)
Provides:       libxcb-res.so.0()(64bit)
Provides:       libxcb-screensaver.so.0()(64bit)
Provides:       libxcb-shape.so.0()(64bit)
Provides:       libxcb-shm.so.0()(64bit)
Provides:       libxcb-sync.so.1()(64bit)
Provides:       libxcb-xf86dri.so.0()(64bit)
Provides:       libxcb-xfixes.so.0()(64bit)
Provides:       libxcb-xinerama.so.0()(64bit)
Provides:       libxcb-xinput.so.0()(64bit)
Provides:       libxcb-xkb.so.1()(64bit)
Provides:       libxcb-xv.so.0()(64bit)
Provides:       libxcb-xvmc.so.0()(64bit)
%endif

%description
X C Binding (XCB) library providing a C interface to the X11 protocol.

%prep
%setup -q -n libxcb-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static --enable-xinput --enable-xkb
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static --enable-xinput --enable-xkb
%endif
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la
rm -rf %{buildroot}%{_docdir}/libxcb

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for libxcb
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libxcb.

%files devel
%license COPYING
%{_includedir}/xcb/
%{multilibdir}/libxcb*.so
%{multilibdir}/pkgconfig/xcb*.pc
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libxcb.so.1*
%{multilibdir}/libxcb-*.so.*
%{_mandir}/*

%changelog
* Tue Dec 22 2026 Maqui Linux <info@maquilinux.org> - 1.17.0-2.m264
- Rebuild so pkgconfig() Provides are generated
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.17.0-1.m264
- Initial package for Maqui Linux 26.4