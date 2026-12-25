%global source0_sha256 62c34e21d06264687faea7edbf63632c9f04d55e72114aa4a57bb95e4f888a0b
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

Name:           xcb-util-wm
Version:        0.4.2
Release:        1.m264%{?dist}
Summary:        XCB EWMH and ICCCM libraries
License:        MIT
URL:            https://xcb.freedesktop.org/
Source0:        https://xcb.freedesktop.org/dist/xcb-util-wm-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  libxcb-devel
BuildRequires:  xorgproto
BuildRequires:  xorg-util-macros
BuildRequires:  libtool

%if "%{_target_cpu}" == "x86_64"
Provides:       libxcb-ewmh.so.2()(64bit)
Provides:       libxcb-icccm.so.4()(64bit)
%endif

%description
The xcb-util-wm package provides the XCB EWMH and ICCCM helper library on top of the X protocol C-language Binding.
%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n xcb-util-wm-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --disable-static --libdir=%{multilibdir}
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --disable-static --libdir=%{multilibdir}
%endif
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for xcb-util-wm
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against xcb-util-wm.

%files devel
%license COPYING
%{_includedir}/xcb/xcb_ewmh.h
%{_includedir}/xcb/xcb_icccm.h
%{multilibdir}/libxcb-ewmh.so
%{multilibdir}/libxcb-icccm.so
%{multilibdir}/pkgconfig/xcb-ewmh.pc
%{multilibdir}/pkgconfig/xcb-icccm.pc
%endif

%files
%license COPYING
%{multilibdir}/libxcb-ewmh.so.2*
%{multilibdir}/libxcb-icccm.so.4*

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 0.4.1-1.m264
- Initial package for Maqui Linux 26.4
