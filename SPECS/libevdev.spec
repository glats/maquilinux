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
Source0:        https://www.freedesktop.org/software/libevdev/libevdev-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  python3
BuildRequires:  doxygen

%if "%{_target_cpu}" == "x86_64"
Provides:       libevdev.so.2()(64bit)
%endif

%description
Library for handling evdev kernel devices.

%prep
%setup -q -n libevdev-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static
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
Summary:        Development files for libevdev
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libevdev.

%files devel
%license COPYING
%{_includedir}/libevdev/
%{multilibdir}/libevdev.so
%{multilibdir}/pkgconfig/libevdev.pc
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libevdev.so.2*
%{_bindir}/evdev-*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.13.2-1.m264
- Initial package for Maqui Linux 26.4