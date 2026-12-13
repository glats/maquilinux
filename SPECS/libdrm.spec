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

Name:           libdrm
Version:        2.4.134
Release:        1.m264%{?dist}
Summary:        Direct Rendering Manager headers and user-space API
License:        MIT
URL:            https://dri.freedesktop.org/libdrm/
Source0:        https://dri.freedesktop.org/libdrm/libdrm-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  libpciaccess-devel
BuildRequires:  valgrind-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libdrm.so.2()(64bit)
Provides:       libdrm_amdgpu.so.1()(64bit)
Provides:       libdrm_nouveau.so.2()(64bit)
Provides:       libdrm_radeon.so.1()(64bit)
%endif

%description
Direct Rendering Manager (DRM) headers and user-space API library.

%prep
%setup -q -n libdrm-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Dudev=true -Dvalgrind=true -Dfreedreno=enabled -Dvc4=enabled -Detnaviv=enabled -Dtegra=enabled
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Dudev=true -Dvalgrind=true -Dfreedreno=enabled -Dvc4=enabled -Detnaviv=enabled -Dtegra=enabled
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
Summary:        Development files for libdrm
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libdrm.

%files devel
%license COPYING
%{_includedir}/libdrm/
%{multilibdir}/libdrm*.so
%{multilibdir}/pkgconfig/libdrm*.pc
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libdrm.so.2*
%{multilibdir}/libdrm_amdgpu.so.1*
%{multilibdir}/libdrm_nouveau.so.2*
%{multilibdir}/libdrm_radeon.so.1*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2.4.134-1.m264
- Initial package for Maqui Linux 26.4