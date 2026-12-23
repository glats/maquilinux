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

Name:           libwebp
Version:        1.5.0
Release:        1.m264%{?dist}
Summary:        WebP image format library
License:        BSD-3-Clause
URL:            https://developers.google.com/speed/webp/
Source0:        https://storage.googleapis.com/downloads.webmproject.org/releases/webp/libwebp-%{version}.tar.gz

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  libpng-devel
BuildRequires:  libjpeg-turbo-devel


%if "%{_target_cpu}" == "x86_64"
Provides:       libwebp.so.7()(64bit)
Provides:       libwebpdemux.so.2()(64bit)
Provides:       libwebpmux.so.3()(64bit)
%endif

%description
WebP image format library.

%prep
%setup -q -n libwebp-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
cmake -B build -DCMAKE_INSTALL_PREFIX=%{_prefix} -DCMAKE_INSTALL_LIBDIR=%{multilibdir} -DBUILD_SHARED_LIBS=ON -DWEBP_BUILD_CWEBP=ON -DWEBP_BUILD_DWEBP=ON -DWEBP_BUILD_VWEBP=ON -DWEBP_BUILD_IMG2WEBP=ON -DWEBP_BUILD_ANIM_UTILS=ON -DWEBP_BUILD_EXTRAS=ON -DWEBP_HAVE_GIF=OFF -DWEBP_HAVE_TIFF=OFF
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
cmake -B build -DCMAKE_INSTALL_PREFIX=%{_prefix} -DCMAKE_INSTALL_LIBDIR=%{multilibdir} -DBUILD_SHARED_LIBS=ON -DWEBP_BUILD_CWEBP=ON -DWEBP_BUILD_DWEBP=ON -DWEBP_BUILD_VWEBP=ON -DWEBP_BUILD_IMG2WEBP=ON -DWEBP_BUILD_ANIM_UTILS=ON -DWEBP_BUILD_EXTRAS=ON -DWEBP_HAVE_GIF=OFF -DWEBP_HAVE_TIFF=OFF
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
Summary:        Development files for libwebp
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libwebp.

%files devel
%license COPYING
%{_includedir}/webp/
%{multilibdir}/libwebp.so
%{multilibdir}/libwebpdemux.so
%{multilibdir}/libwebpmux.so
%{multilibdir}/pkgconfig/libwebp.pc
%{multilibdir}/pkgconfig/libwebpdemux.pc
%{multilibdir}/pkgconfig/libwebpmux.pc
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libwebp.so.7*
%{multilibdir}/libwebpdemux.so.2*
%{multilibdir}/libwebpmux.so.3*
%{_bindir}/cwebp
%{_bindir}/dwebp
%{_bindir}/vwebp
%{_bindir}/img2webp
%{_bindir}/webpinfo
%{_bindir}/webpmux
%{_bindir}/gif2webp

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.5.0-1.m264
- Initial package for Maqui Linux 26.4