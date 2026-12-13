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

Name:           libepoxy
Version:        1.5.10
Release:        1.m264%{?dist}
Summary:        OpenGL function pointer management library
License:        MIT
URL:            https://github.com/anholt/libepoxy
Source0:        https://github.com/anholt/libepoxy/releases/download/%{version}/libepoxy-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  libdrm-devel
BuildRequires:  libglvnd-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libepoxy.so.0()(64bit)
%endif

%description
Epoxy is a library for handling OpenGL function pointer management.

%prep
%setup -q -n libepoxy-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Degl=yes -Dglx=yes -Dx11=yes -Dtests=false
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Degl=yes -Dglx=yes -Dx11=yes -Dtests=false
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
Summary:        Development files for libepoxy
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libepoxy.

%files devel
%license COPYING
%{_includedir}/epoxy/
%{multilibdir}/libepoxy.so
%{multilibdir}/pkgconfig/epoxy.pc
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libepoxy.so.0*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.5.10-1.m264
- Initial package for Maqui Linux 26.4