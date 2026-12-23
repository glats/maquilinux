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

Name:           brotli
Version:        1.1.0
Release:        1.m264%{?dist}
Summary:        Brotli compression library
License:        MIT
URL:            https://github.com/google/brotli
Source0:        https://github.com/google/brotli/archive/refs/tags/v%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  gcc

%if "%{_target_cpu}" == "x86_64"
Provides:       libbrotlicommon.so.1()(64bit)
Provides:       libbrotlienc.so.1()(64bit)
Provides:       libbrotlidec.so.1()(64bit)
%endif

%description
Brotli is a generic-purpose lossless compression algorithm that compresses data using a combination of a modern variant of the LZ77 algorithm, Huffman coding and 2nd order context modeling.

%prep
%setup -q -n brotli-%{version}

%build
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=%{_prefix} -DCMAKE_INSTALL_LIBDIR=%{multilibdir} -DBUILD_TESTING=OFF
cmake --build build %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install build
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for brotli
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against brotli.

%files devel
%license LICENSE
%{_includedir}/brotli/
%{multilibdir}/libbrotlicommon.so
%{multilibdir}/libbrotlienc.so
%{multilibdir}/libbrotlidec.so
%{multilibdir}/pkgconfig/libbrotlicommon.pc
%{multilibdir}/pkgconfig/libbrotlienc.pc
%{multilibdir}/pkgconfig/libbrotlidec.pc
%endif

%files
%license LICENSE
/%{multilibdir}/libbrotlicommon.so.1*
/%{multilibdir}/libbrotlienc.so.1*
/%{multilibdir}/libbrotlidec.so.1*
%{_bindir}/brotli

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 1.1.0-1.m264
- Initial package for Maqui Linux 26.4
