%global source0_sha256 3e15d4f0e22d8ddbfbb9f5d77db43eacd7a304029bf25a6166cc63caa96d04ba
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

Name:           xcb-util-renderutil
Version:        0.3.10
Release:        1.m264%{?dist}
Summary:        XCB render utility library
License:        MIT
URL:            https://xcb.freedesktop.org/
Source0:        https://xcb.freedesktop.org/dist/xcb-util-renderutil-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  libxcb-devel
BuildRequires:  xorgproto
BuildRequires:  xorg-util-macros
BuildRequires:  libtool
BuildRequires:  pkgconf

%if "%{_target_cpu}" == "x86_64"
Provides:       libxcb-render-util.so.0()(64bit)
%endif

%description
The xcb-util-renderutil package provides the XCB render utility helper library on top of the X protocol C-language Binding.
%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n xcb-util-renderutil-%{version}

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
Summary:        Development files for xcb-util-renderutil
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against xcb-util-renderutil.

%files devel
%license COPYING
%{_includedir}/xcb/xcb_renderutil.h
%{multilibdir}/libxcb-render-util.so
%{multilibdir}/pkgconfig/xcb-renderutil.pc
%endif

%files
%license COPYING
%{multilibdir}/libxcb-render-util.so.0*

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 0.4.1-1.m264
- Initial package for Maqui Linux 26.4
