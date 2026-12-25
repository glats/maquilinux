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

Name:           libinput
Version:        1.32.0
Release:        1.m264%{?dist}
Summary:        Input device management and event handling library
License:        MIT
URL:            https://wayland.freedesktop.org/libinput/
Source0:        libinput-%{version}.tar.gz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  libevdev-devel
BuildRequires:  mtdev-devel
BuildRequires:  libudev-devel
BuildRequires:  libwacom-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libinput.so.10()(64bit)
%endif

%description
Input device management and event handling library for Wayland compositors.

%prep
%setup -q -n libinput-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddocumentation=false -Dtests=false -Dudev-dir=%{_prefix}/lib/udev
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddocumentation=false -Dtests=false -Dudev-dir=%{_prefix}/lib/udev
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
Summary:        Development files for libinput
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libinput.

%files devel
%license COPYING
%{_includedir}/libinput.h
%{multilibdir}/libinput.so
%{multilibdir}/pkgconfig/libinput.pc
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libinput.so.10*
%{_bindir}/libinput*
%{_prefix}/lib/udev/rules.d/
%{_prefix}/lib/udev/libinput-*
%{_libexecdir}/libinput/
%{_datadir}/libinput/
%{_datadir}/zsh/site-functions/_libinput
%{_mandir}/man1/libinput*.1*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.32.0-1.m264
- Initial package for Maqui Linux 26.4