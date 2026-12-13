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

Name:           pixman
Version:        0.46.4
Release:        1.m264%{?dist}
Summary:        Low-level library for pixel manipulation
License:        MIT
URL:            https://cairographics.org/
Source0:        https://cairographics.org/releases/pixman-%{version}.tar.gz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf

%if "%{_target_cpu}" == "x86_64"
Provides:       libpixman-1.so.0()(64bit)
%endif

%description
Pixman is a low-level library for pixel manipulation, used by cairo and other
graphics libraries.

%prep
%setup -q -n pixman-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson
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
Summary:        Development files for pixman
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against pixman.

%files devel
%license COPYING
%{_includedir}/pixman-1/
%{multilibdir}/libpixman-1.so
%{multilibdir}/pkgconfig/pixman-1.pc
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libpixman-1.so.0*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 0.46.4-1.m264
- Initial package for Maqui Linux 26.4