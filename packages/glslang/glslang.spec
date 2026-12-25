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

Name:           glslang
Version:        1.4.370.0
Release:        1.m264%{?dist}
Summary:        OpenGL and OpenGL ES shader front end and validator
License:        BSD-3-Clause
URL:            https://github.com/KhronosGroup/glslang
Source0:        https://github.com/KhronosGroup/glslang/archive/refs/tags/%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  python3
BuildRequires:  spirv-tools-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libglslang.so()(64bit)
Provides:       libSPIRV.so()(64bit)
Provides:       libglslang-default-resource-limits.so()(64bit)
%endif

%description
glslang is an OpenGL and OpenGL ES shader front end and validator.

%prep
%setup -q -n glslang-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
cmake -B build -DCMAKE_INSTALL_PREFIX=%{_prefix} -DCMAKE_INSTALL_LIBDIR=%{multilibdir} -DBUILD_SHARED_LIBS=ON -DBUILD_TESTING=OFF -DENABLE_GLSLANG_BINARIES=ON
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
cmake -B build -DCMAKE_INSTALL_PREFIX=%{_prefix} -DCMAKE_INSTALL_LIBDIR=%{multilibdir} -DBUILD_SHARED_LIBS=ON -DBUILD_TESTING=OFF -DENABLE_GLSLANG_BINARIES=ON
%endif
cmake --build build -- %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install build
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for glslang
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against glslang.

%files devel
%license LICENSE.txt
%{_includedir}/glslang/
%{_includedir}/SPIRV/
%{multilibdir}/libglslang.so
%{multilibdir}/libSPIRV.so
%{multilibdir}/libglslang-default-resource-limits.so
%{multilibdir}/pkgconfig/glslang.pc
%{multilibdir}/pkgconfig/SPIRV.pc
%endif

%files
%license LICENSE.txt
%doc README.md
%{multilibdir}/libglslang*.so*
%{multilibdir}/libSPIRV*.so*
%{_bindir}/glslang*
%{_bindir}/spirv-remap

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.4.370.0-1.m264
- Initial package for Maqui Linux 26.4