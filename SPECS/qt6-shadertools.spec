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

Name:           qt6-shadertools
Version:        6.8.1
Release:        1.m264%{?dist}
Summary:        Qt 6 shader tools module
License:        LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only
URL:            https://www.qt.io/
Source0:        https://download.qt.io/official_releases/qt/6.8/%{version}/submodules/qtshadertools-everywhere-src-%{version}.tar.xz

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  qt6-base-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libQt6ShaderTools.so.6()(64bit)
%endif

%description
Qt 6 shader tools module providing shader compilation and inspection utilities.

%prep
%setup -q -n qtshadertools-everywhere-src-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%endif

cmake -B build -G Ninja \
    -DCMAKE_INSTALL_PREFIX=%{_prefix} \
    -DCMAKE_INSTALL_LIBDIR=%{multilibdir} \
    -DCMAKE_BUILD_TYPE=Release

cmake --build build -- %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install build

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
rm -rf %{buildroot}%{_datadir}/qt6
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for qt6-shadertools
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against qt6-shadertools.

%files devel
%license LICENSES/*
%{_includedir}/qt6/QtShaderTools/
%{multilibdir}/libQt6ShaderTools.so
%{multilibdir}/pkgconfig/Qt6ShaderTools.pc
%{multilibdir}/cmake/Qt6ShaderTools/
%endif

%files
%license LICENSES/*
%doc README.md
%{multilibdir}/libQt6ShaderTools.so.6*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 6.8.1-1.m264
- Initial package for Maqui Linux 26.4