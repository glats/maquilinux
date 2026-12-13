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

Name:           spirv-tools
Version:        2026.5
Release:        1.m264%{?dist}
Summary:        SPIR-V Tools
License:        Apache-2.0
URL:            https://github.com/KhronosGroup/SPIRV-Tools
Source0:        https://github.com/KhronosGroup/SPIRV-Tools/archive/refs/tags/v%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  python3
BuildRequires:  spirv-headers-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libSPIRV-Tools.so()(64bit)
Provides:       libSPIRV-Tools-opt.so()(64bit)
Provides:       libSPIRV-Tools-link.so()(64bit)
Provides:       libSPIRV-Tools-reduce.so()(64bit)
%endif

%description
SPIR-V Tools for processing SPIR-V modules.

%prep
%setup -q -n SPIRV-Tools-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
cmake -B build -DCMAKE_INSTALL_PREFIX=%{_prefix} -DCMAKE_INSTALL_LIBDIR=%{multilibdir} -DBUILD_SHARED_LIBS=ON -DSPIRV_WERROR=OFF -DSPIRV_SKIP_TESTS=ON
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
cmake -B build -DCMAKE_INSTALL_PREFIX=%{_prefix} -DCMAKE_INSTALL_LIBDIR=%{multilibdir} -DBUILD_SHARED_LIBS=ON -DSPIRV_WERROR=OFF -DSPIRV_SKIP_TESTS=ON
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
Summary:        Development files for spirv-tools
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against spirv-tools.

%files devel
%license LICENSE
%{_includedir}/spirv-tools/
%{multilibdir}/libSPIRV-Tools*.so
%{multilibdir}/pkgconfig/SPIRV-Tools*.pc
%endif

%files
%license LICENSE
%doc README.md
%{multilibdir}/libSPIRV-Tools*.so*
%{_bindir}/spirv-*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2026.5-1.m264
- Initial package for Maqui Linux 26.4