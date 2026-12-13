%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           vulkan-headers
Version:        1.4.370
Release:        1.m264%{?dist}
Summary:        Vulkan Header files and API registry
License:        Apache-2.0
URL:            https://www.khronos.org/vulkan/
Source0:        https://github.com/KhronosGroup/Vulkan-Headers/archive/refs/tags/v%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  python3

%description
Vulkan Header files and API registry.

%prep
%setup -q -n Vulkan-Headers-%{version}

%build
cmake -B build -DCMAKE_INSTALL_PREFIX=%{_prefix} -DCMAKE_INSTALL_LIBDIR=%{_libdir} -DBUILD_TESTS=OFF
cmake --build build -- %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install build

%files
%license LICENSE.txt
%doc README.md
%{_includedir}/vulkan/
%{_datadir}/vulkan/registry/
%{_datadir}/cmake/VulkanHeaders/

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.4.370-1.m264
- Initial package for Maqui Linux 26.4