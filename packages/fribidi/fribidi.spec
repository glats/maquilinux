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

Name:           fribidi
Version:        1.0.16
Release:        1.m264%{?dist}
Summary:        Free Implementation of the Unicode Bidirectional Algorithm
License:        LGPL-2.1-or-later
URL:            https://github.com/fribidi/fribidi
Source0:        https://github.com/fribidi/fribidi/releases/download/v%{version}/fribidi-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf

%if "%{_target_cpu}" == "x86_64"
Provides:       libfribidi.so.0()(64bit)
%endif

%description
Fribidi is a Free Implementation of the Unicode Bidirectional Algorithm.

%prep
%setup -q -n fribidi-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddocs=false -Dtests=false
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Ddocs=false -Dtests=false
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
Summary:        Development files for fribidi
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against fribidi.

%files devel
%license COPYING
%{_includedir}/fribidi/
%{multilibdir}/libfribidi.so
%{multilibdir}/pkgconfig/fribidi.pc
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libfribidi.so.0*
%{_bindir}/fribidi

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.0.16-1.m264
- Initial package for Maqui Linux 26.4