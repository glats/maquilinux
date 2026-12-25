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

Name:           xcb-util
Version:        0.4.1
Release:        1.m264%{?dist}
Summary:        XCB utility libraries for atoms, auxiliary calls and events
License:        MIT
URL:            https://xcb.freedesktop.org/
Source0:        https://xcb.freedesktop.org/dist/xcb-util-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  libxcb-devel
BuildRequires:  xorg-util-macros
BuildRequires:  libtool

%if "%{_target_cpu}" == "x86_64"
Provides:       libxcb-util.so.1()(64bit)
%endif

%description
The xcb-util package provides additional utility functions on top of the
X protocol C-language Binding: atom lookup, auxiliary requests and event
dispatch.

%prep
%setup -q -n xcb-util-%{version}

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
Summary:        Development files for xcb-util
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against xcb-util.

%files devel
%license COPYING
%{_includedir}/xcb/xcb_atom.h
%{_includedir}/xcb/xcb_aux.h
%{_includedir}/xcb/xcb_event.h
%{_includedir}/xcb/xcb_util.h
%{multilibdir}/libxcb-util.so
%{multilibdir}/pkgconfig/xcb-atom.pc
%{multilibdir}/pkgconfig/xcb-aux.pc
%{multilibdir}/pkgconfig/xcb-event.pc
%{multilibdir}/pkgconfig/xcb-util.pc
%endif

%files
%license COPYING
%{multilibdir}/libxcb-util.so.1*

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 0.4.1-1.m264
- Initial package for Maqui Linux 26.4
