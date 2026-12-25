%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           libpng
Version:        1.6.43
Release:        1.m264%{?dist}
Summary:        Portable Network Graphics (PNG) library
License:        zlib
URL:            http://www.libpng.org/pub/png/libpng.html
Source0:        https://downloads.sourceforge.net/libpng/libpng-%{version}.tar.xz

BuildRequires:  zlib-devel

%description
libpng is the official PNG reference library.

%prep
%setup -q -n libpng-%{version}

%build
./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu --disable-static
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} libdir=/usr/lib/x86_64-linux-gnu install
rm -f /usr/lib/x86_64-linux-gnu/*.la

%files
%license LICENSE
%doc CHANGES README TODO
/usr/lib/x86_64-linux-gnu/libpng*.so.*
%{_bindir}/libpng-config
%{_bindir}/libpng16-config
%{_bindir}/png-fix-itxt
%{_bindir}/pngfix
%{_mandir}/man3/*
%{_mandir}/man5/*

%package devel
Summary:        Development files for libpng
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libpng.

%files devel
%license LICENSE
%{_includedir}/libpng16/
%{_includedir}/pngconf.h
%{_includedir}/pnglibconf.h
%{_includedir}/png.h
/usr/lib/x86_64-linux-gnu/pkgconfig/
/usr/lib/x86_64-linux-gnu/libpng.so
/usr/lib/x86_64-linux-gnu/libpng.la
/usr/lib/x86_64-linux-gnu/libpng16.so
/usr/lib/x86_64-linux-gnu/libpng16.la

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 1.6.43-1.m264
- Initial package for Maqui Linux 26.4