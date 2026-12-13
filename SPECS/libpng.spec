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

Name:           libpng
Version:        1.6.47
Release:        1.m264%{?dist}
Summary:        PNG reference library
License:        zlib
URL:            http://www.libpng.org/pub/png/libpng.html
Source0:        https://download.sourceforge.net/libpng/libpng-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  zlib-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libpng16.so.16()(64bit)
%endif

%description
PNG (Portable Network Graphics) reference library.

%prep
%setup -q -n libpng-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static
%endif
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for libpng
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libpng.

%files devel
%license LICENSE
%{_includedir}/png.h
%{_includedir}/pngconf.h
%{_includedir}/pnglibconf.h
%{multilibdir}/libpng16.so
%{multilibdir}/pkgconfig/libpng16.pc
%{multilibdir}/pkgconfig/libpng.pc
%endif

%files
%license LICENSE
%doc README.md
%{multilibdir}/libpng16.so.16*
%{_bindir}/pngfix
%{_bindir}/png-fix-itxt

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.6.47-1.m264
- Initial package for Maqui Linux 26.4