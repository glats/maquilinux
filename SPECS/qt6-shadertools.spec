%global source0_sha256 55b70cd632473a8043c74ba89310f7ba9c5041d253bc60e7ae1fa789169c4846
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
Source0:        https://download.qt.io/archive/qt/6.8/%{version}/submodules/qtshadertools-everywhere-src-%{version}.tar.xz

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  qt6-base-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libQt6ShaderTools.so.6()(64bit)
%endif

%description
Qt 6 shader tools module providing shader compilation and inspection utilities.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n qtshadertools-everywhere-src-%{version}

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
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/qt6-shadertools-all.list
find . -type l -printf '/%%P\n' | LC_ALL=C sort | grep -E '^%{multilibdir}/lib[^/]*\.so$' > %{_builddir}/qt6-shadertools-sym.list || :
grep -E '^/usr/include/|/pkgconfig/|/cmake/|/mkspecs/|/metatypes/|/modules/|\.prl$|/qt6/bin/|^/usr/bin/' %{_builddir}/qt6-shadertools-all.list | cat - %{_builddir}/qt6-shadertools-sym.list | LC_ALL=C sort -u > %{_builddir}/qt6-shadertools-devel.list
grep -vxFf %{_builddir}/qt6-shadertools-devel.list %{_builddir}/qt6-shadertools-all.list > %{_builddir}/qt6-shadertools-main.list || :

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for qt6-shadertools
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against qt6-shadertools.

%files devel -f %{_builddir}/qt6-shadertools-devel.list
%license LICENSES/*
%endif

%files -f %{_builddir}/qt6-shadertools-main.list
%license LICENSES/*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 6.8.1-1.m264
- Initial package for Maqui Linux 26.4