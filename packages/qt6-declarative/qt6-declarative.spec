%global source0_sha256 95d15d5c1b6adcedb1df6485219ad13b8dc1bb5168b5151f2f1f7246a4c039fc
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

Name:           qt6-declarative
Version:        6.8.1
Release:        1.m264%{?dist}
Summary:        Qt 6 declarative module (QML)
License:        LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only
URL:            https://www.qt.io/
Source0:        https://download.qt.io/archive/qt/6.8/%{version}/submodules/qtdeclarative-everywhere-src-%{version}.tar.xz

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  qt6-base-devel
BuildRequires:  qt6-shadertools-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libQt6Qml.so.6()(64bit)
Provides:       libQt6QmlModels.so.6()(64bit)
Provides:       libQt6QmlWorkerScript.so.6()(64bit)
Provides:       libQt6Quick.so.6()(64bit)
Provides:       libQt6QuickTemplates2.so.6()(64bit)
Provides:       libQt6QuickWidgets.so.6()(64bit)
%endif

%description
Qt 6 declarative module providing QML and Quick.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n qtdeclarative-everywhere-src-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%endif

export CXXFLAGS="${CXXFLAGS} -include cstdint"
cmake -B build -G Ninja \
    -DCMAKE_INSTALL_PREFIX=%{_prefix} \
    -DCMAKE_INSTALL_LIBDIR=%{multilibdir} \
    -DCMAKE_BUILD_TYPE=Release \
    -DQT_BUILD_EXAMPLES=OFF \
    -DQT_BUILD_TESTS=OFF

cmake --build build -- %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install build

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
rm -rf %{buildroot}%{_datadir}/qt6
%endif

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/qt6-declarative-all.list
find . -type l -printf '/%%P\n' | LC_ALL=C sort | grep -E '^/usr/lib(/[^/]+-linux-gnu)?/lib[^/]*\.so$' > %{_builddir}/qt6-declarative-sym.list || :
grep -E '^/usr/include/|/pkgconfig/|/cmake/|/mkspecs/|/metatypes/|/modules/|\.prl$|/qt6/bin/|^/usr/bin/' %{_builddir}/qt6-declarative-all.list | cat - %{_builddir}/qt6-declarative-sym.list | LC_ALL=C sort -u > %{_builddir}/qt6-declarative-devel.list
grep -vxFf %{_builddir}/qt6-declarative-devel.list %{_builddir}/qt6-declarative-all.list > %{_builddir}/qt6-declarative-main.list || :

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for qt6-declarative
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against qt6-declarative.

%files devel -f %{_builddir}/qt6-declarative-devel.list
%license LICENSES/*
%endif

%files -f %{_builddir}/qt6-declarative-main.list
%license LICENSES/*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 6.8.1-1.m264
- Initial package for Maqui Linux 26.4