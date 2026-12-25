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

Name:           libevdev
Version:        1.13.2
Release:        1.m264%{?dist}
Summary:        Library for handling evdev kernel devices
License:        MIT
URL:            https://www.freedesktop.org/projects/libevdev
Source0:        libevdev-%{version}.tar.gz

BuildRequires:  pkgconf
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  python3
BuildRequires:  doxygen

%if "%{_target_cpu}" == "x86_64"
Provides:       libevdev.so.2()(64bit)
%endif

%description
Library for handling evdev kernel devices.

%prep
%setup -q -n libevdev-libevdev-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
meson setup build --prefix=%{_prefix} --libdir=%{multilibdir} --buildtype=plain -Ddocumentation=disabled -Dtests=disabled -Dtools=disabled
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
meson setup build --prefix=%{_prefix} --libdir=%{multilibdir} --buildtype=plain -Ddocumentation=disabled -Dtests=disabled -Dtools=disabled
%endif
ninja -C build %{?_smp_mflags}

%install
DESTDIR=%{buildroot} ninja -C build install

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for libevdev
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libevdev.

%files devel
%license COPYING
%{_includedir}/libevdev-1.0/libevdev/
%{multilibdir}/libevdev.so
%{multilibdir}/pkgconfig/libevdev.pc
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libevdev.so.2*
%{_mandir}/man3/libevdev.3*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.13.2-1.m264
- Initial package for Maqui Linux 26.4