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

Name:           vulkan-loader
Version:        1.4.370
Release:        1.m264%{?dist}
Summary:        Vulkan ICD Loader
License:        Apache-2.0
URL:            https://www.khronos.org/vulkan/
Source0:        https://github.com/KhronosGroup/Vulkan-Loader/archive/refs/tags/v%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  python3
BuildRequires:  vulkan-headers-devel
BuildRequires:  libxcb-devel
BuildRequires:  wayland-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libvulkan.so.1()(64bit)
%endif

%description
Vulkan Installable Client Driver (ICD) Loader.

%prep
%setup -q -n Vulkan-Loader-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
cmake -B build -DCMAKE_INSTALL_PREFIX=%{_prefix} -DCMAKE_INSTALL_LIBDIR=%{multilibdir} -DBUILD_TESTS=OFF -DBUILD_WSI_XCB_SUPPORT=ON -DBUILD_WSI_WAYLAND_SUPPORT=ON
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
cmake -B build -DCMAKE_INSTALL_PREFIX=%{_prefix} -DCMAKE_INSTALL_LIBDIR=%{multilibdir} -DBUILD_TESTS=OFF -DBUILD_WSI_XCB_SUPPORT=ON -DBUILD_WSI_WAYLAND_SUPPORT=ON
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
Summary:        Development files for vulkan-loader
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against vulkan-loader.

%files devel
%license LICENSE.txt
%{_includedir}/vulkan/
%{multilibdir}/libvulkan.so
%{multilibdir}/pkgconfig/vulkan.pc
%endif

%files
%license LICENSE.txt
%doc README.md
%{multilibdir}/libvulkan.so.1*
%{_datadir}/vulkan/icd.d/
%{_datadir}/vulkan/implicit_layer.d/

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.4.370-1.m264
- Initial package for Maqui Linux 26.4