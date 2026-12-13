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

Name:           yaml-cpp
Version:        0.9.0
Release:        1.m264%{?dist}
Summary:        YAML parser and emitter in C++
License:        MIT
URL:            https://github.com/jbeder/yaml-cpp
Source0:        https://github.com/jbeder/yaml-cpp/archive/refs/tags/yaml-cpp-%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  ninja

%if "%{_target_cpu}" == "x86_64"
Provides:       libyaml-cpp.so.0.9()(64bit)
%endif

%description
A YAML parser and emitter in C++ matching the YAML 1.2 spec.

%prep
%setup -q -n yaml-cpp-yaml-cpp-%{version}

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
    -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_SHARED_LIBS=ON \
    -DYAML_CPP_BUILD_TESTS=OFF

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
Summary:        Development files for yaml-cpp
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against yaml-cpp.

%files devel
%license LICENSE
%{_includedir}/yaml-cpp/
%{multilibdir}/libyaml-cpp.so
%{multilibdir}/pkgconfig/yaml-cpp.pc
%{multilibdir}/cmake/yaml-cpp/
%endif

%files
%license LICENSE
%doc README.md
%{multilibdir}/libyaml-cpp.so.0.9*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 0.9.0-1.m264
- Initial package for Maqui Linux 26.4