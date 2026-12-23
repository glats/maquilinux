%global source0_sha256 7d26bdd22ada1173c8c537d6bea68e31a2bad9a019419d4572f24a1614d98e87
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
Source0:        https://github.com/KhronosGroup/Vulkan-Headers/archive/refs/tags/v%{version}.tar.gz#/Vulkan-Headers-%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  python3

%description
Vulkan Header files and API registry.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n Vulkan-Headers-%{version}

%build
cmake -B build -DCMAKE_INSTALL_PREFIX=%{_prefix} -DCMAKE_INSTALL_LIBDIR=%{_libdir} -DBUILD_TESTS=OFF
cmake --build build -- %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install build

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/vulkan-headers-files.list

%files -f %{_builddir}/vulkan-headers-files.list
%license LICENSE.md
%doc README.md

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.4.370-1.m264
- Initial package for Maqui Linux 26.4