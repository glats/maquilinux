%global source0_sha256 7c260a5294412aed429df1da2f8afd3bd07b7cba3fec772fba15a613a6d5c638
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

Name:           xcb-util-keysyms
Version:        0.4.1
Release:        1.m264%{?dist}
Summary:        XCB keysyms library
License:        MIT
URL:            https://xcb.freedesktop.org/
Source0:        https://xcb.freedesktop.org/dist/xcb-util-keysyms-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  libxcb-devel
BuildRequires:  xorgproto
BuildRequires:  xorg-util-macros
BuildRequires:  libtool

%if "%{_target_cpu}" == "x86_64"
Provides:       libxcb-keysyms.so.1()(64bit)
%endif

%description
The xcb-util-keysyms package provides the XCB keysyms helper library on top of the X protocol C-language Binding.
%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n xcb-util-keysyms-%{version}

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
Summary:        Development files for xcb-util-keysyms
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against xcb-util-keysyms.

%files devel
%license COPYING
%{_includedir}/xcb/xcb_keysyms.h
%{multilibdir}/libxcb-keysyms.so
%{multilibdir}/pkgconfig/xcb-keysyms.pc
%endif

%files
%license COPYING
%{multilibdir}/libxcb-keysyms.so.1*

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 0.4.1-1.m264
- Initial package for Maqui Linux 26.4
