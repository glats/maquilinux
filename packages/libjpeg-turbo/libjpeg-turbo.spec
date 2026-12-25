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

Name:           libjpeg-turbo
Version:        3.0.2
Release:        1.m264%{?dist}
Summary:        SIMD-accelerated JPEG codec library
License:        BSD-3-Clause
URL:            https://libjpeg-turbo.org/
Source0:        https://github.com/libjpeg-turbo/libjpeg-turbo/releases/download/%{version}/libjpeg-turbo-%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  ninja


%if "%{_target_cpu}" == "x86_64"
Provides:       libjpeg.so.62()(64bit)
Provides:       libturbojpeg.so.0()(64bit)
%endif

%description
libjpeg-turbo is a SIMD-accelerated JPEG codec library.

%prep
%setup -q -n libjpeg-turbo-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
cmake -B build -DCMAKE_INSTALL_PREFIX=%{_prefix} -DCMAKE_INSTALL_LIBDIR=%{multilibdir} -DENABLE_STATIC=OFF -DWITH_SIMD=OFF
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
cmake -B build -DCMAKE_INSTALL_PREFIX=%{_prefix} -DCMAKE_INSTALL_LIBDIR=%{multilibdir} -DENABLE_STATIC=OFF -DWITH_SIMD=OFF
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
Summary:        Development files for libjpeg-turbo
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libjpeg-turbo.

%files devel
%license LICENSE.md
%{_includedir}/jconfig.h
%{_includedir}/jerror.h
%{_includedir}/jmorecfg.h
%{_includedir}/jpeglib.h
%{_includedir}/turbojpeg.h
%{multilibdir}/libjpeg.so
%{multilibdir}/libturbojpeg.so
%{multilibdir}/pkgconfig/libjpeg.pc
%{multilibdir}/pkgconfig/libturbojpeg.pc
%{multilibdir}/cmake/libjpeg-turbo/
%endif

%files
%license LICENSE.md
%doc README.md
%{_docdir}/libjpeg-turbo/
%{multilibdir}/libjpeg.so.62*
%{multilibdir}/libturbojpeg.so.0*
%{_bindir}/cjpeg
%{_bindir}/djpeg
%{_bindir}/jpegtran
%{_bindir}/rdjpgcom
%{_bindir}/wrjpgcom
%{_bindir}/tjbench
%{_mandir}/man1/cjpeg.1
%{_mandir}/man1/djpeg.1
%{_mandir}/man1/jpegtran.1
%{_mandir}/man1/rdjpgcom.1
%{_mandir}/man1/wrjpgcom.1
%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 3.0.2-1.m264
- Initial package for Maqui Linux 26.4