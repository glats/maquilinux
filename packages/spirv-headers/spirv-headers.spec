%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           spirv-headers
Version:        1.4.370
Release:        1.m264%{?dist}
Summary:        SPIR-V Headers
License:        MIT
URL:            https://github.com/KhronosGroup/SPIRV-Headers
Source0:        https://github.com/KhronosGroup/SPIRV-Headers/archive/refs/tags/v%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  ninja

%description
SPIR-V Headers for the SPIR-V intermediate language.

%prep
%setup -q -n SPIRV-Headers-%{version}

%build
cmake -B build -DCMAKE_INSTALL_PREFIX=%{_prefix} -DCMAKE_INSTALL_LIBDIR=%{_libdir}
cmake --build build -- %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install build

%files
%license LICENSE
%doc README.md
%{_includedir}/spirv/
%{_datadir}/cmake/SPIRV-Headers/

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.4.370-1.m264
- Initial package for Maqui Linux 26.4