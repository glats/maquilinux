%global source0_sha256 0caf99b0d60970f81ce41c7ba694e5eaaf833227bb2cbcdb2f6dc9666a663c57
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

Name:           xcb-util-cursor
Version:        0.1.5
Release:        1.m264%{?dist}
Summary:        XCB cursor library
License:        MIT
URL:            https://xcb.freedesktop.org/
Source0:        https://xcb.freedesktop.org/dist/xcb-util-cursor-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  libxcb-devel
BuildRequires:  xorgproto
BuildRequires:  xorg-util-macros
BuildRequires:  libtool
BuildRequires:  xcb-util-image-devel
BuildRequires:  xcb-util-renderutil-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libxcb-cursor.so.0()(64bit)
%endif

%description
The xcb-util-cursor package provides the XCB cursor helper library on top of the X protocol C-language Binding.
%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n xcb-util-cursor-%{version}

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
Summary:        Development files for xcb-util-cursor
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against xcb-util-cursor.

%files devel
%license COPYING
%{_includedir}/xcb/xcb_cursor.h
%{multilibdir}/libxcb-cursor.so
%{multilibdir}/pkgconfig/xcb-cursor.pc
%endif

%files
%license COPYING
%{multilibdir}/libxcb-cursor.so.0*

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 0.1.5-1.m264
- Initial package for Maqui Linux 26.4
