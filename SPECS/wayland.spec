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

Name:           wayland
Version:        1.23.0
Release:        1.m264%{?dist}
Summary:        Wayland display server protocol library
License:        MIT
URL:            https://wayland.freedesktop.org/
Source0:        https://gitlab.freedesktop.org/wayland/wayland/-/releases/%{version}/downloads/wayland-%{version}.tar.gz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  libffi-devel
BuildRequires:  expat-devel
BuildRequires:  libxml2-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libwayland-client.so.0()(64bit)
Provides:       libwayland-server.so.0()(64bit)
Provides:       libwayland-cursor.so.0()(64bit)
Provides:       libwayland-egl.so.1()(64bit)
%endif

%description
Wayland display server protocol library.

%prep
%setup -q -n wayland-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddocumentation=false -Ddtd_validation=true
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddocumentation=false -Ddtd_validation=true
%endif
%meson_build

%install
%meson_install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for wayland
Requires:       %{name}%{?_isa} = %{version}-%{release}
Provides:       pkgconfig(wayland-client) = %{version}
Provides:       pkgconfig(wayland-server) = %{version}
Provides:       pkgconfig(wayland-cursor) = %{version}
Provides:       pkgconfig(wayland-egl) = %{version}
Provides:       pkgconfig(wayland-scanner) = %{version}
Provides:       pkgconfig(wayland-egl-backend) = %{version}

%description devel
Headers and libraries for developing against wayland.

%files devel
%license COPYING
%{_includedir}/wayland-util.h
%{_includedir}/wayland-server.h
%{_includedir}/wayland-server-core.h
%{_includedir}/wayland-client.h
%{_includedir}/wayland-client-core.h
%{_includedir}/wayland-cursor.h
%{_includedir}/wayland-egl.h
%{_includedir}/wayland-egl-core.h
%{_includedir}/wayland-server-protocol.h
%{_includedir}/wayland-client-protocol.h
%{_includedir}/wayland-version.h
%{_includedir}/wayland-egl-backend.h
%{multilibdir}/libwayland-client.so
%{multilibdir}/libwayland-server.so
%{multilibdir}/libwayland-cursor.so
%{multilibdir}/libwayland-egl.so
%{multilibdir}/pkgconfig/wayland-client.pc
%{multilibdir}/pkgconfig/wayland-server.pc
%{multilibdir}/pkgconfig/wayland-cursor.pc
%{multilibdir}/pkgconfig/wayland-egl.pc
%{multilibdir}/pkgconfig/wayland-scanner.pc
%{multilibdir}/pkgconfig/wayland-egl-backend.pc
%{_datadir}/wayland/
%{_datadir}/aclocal/wayland-scanner.m4
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libwayland-client.so.0*
%{multilibdir}/libwayland-server.so.0*
%{multilibdir}/libwayland-cursor.so.0*
%{multilibdir}/libwayland-egl.so.1*
%{_bindir}/wayland-scanner

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.23.0-1.m264
- Initial package for Maqui Linux 26.4