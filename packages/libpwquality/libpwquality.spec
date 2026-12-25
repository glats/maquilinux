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

Name:           libpwquality
Version:        1.4.5
Release:        1.m264%{?dist}
Summary:        Library for password quality checking
License:        GPL-2.0-or-later
URL:            https://github.com/libpwquality/libpwquality
Source0:        https://github.com/libpwquality/libpwquality/releases/download/libpwquality-%{version}/libpwquality-%{version}.tar.bz2

BuildRequires:  pkgconf
BuildRequires:  cracklib-devel
BuildRequires:  python3-devel

%if "%{_target_cpu}" == "i686"
%global multilibdir /usr/lib/i386-linux-gnu
%global enable_devel 0
%else
%global multilibdir /usr/lib/x86_64-linux-gnu
%global enable_devel 1
%endif

%description
libpwquality provides functions for checking password quality and
generating random passwords.

%prep
%setup -q -n libpwquality-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --disable-static --libdir=%{multilibdir} --disable-python-bindings
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --disable-static --libdir=%{multilibdir} --disable-python-bindings
%endif
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la
rm -f %{buildroot}%{multilibdir}/security/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for libpwquality
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Development files for libpwquality.

%files devel
%license COPYING
%{_includedir}/pwquality.h
%{multilibdir}/libpwquality.so
%{multilibdir}/pkgconfig/pwquality.pc
%endif

%files
%license COPYING
%doc README
%{multilibdir}/libpwquality.so.*
%{multilibdir}/security/pam_pwquality.so
%{_datadir}/locale/*/LC_MESSAGES/libpwquality.mo
%{_bindir}/pwmake
%{_bindir}/pwscore
%config(noreplace) %{_sysconfdir}/security/pwquality.conf
%{_mandir}/man1/*
%{_mandir}/man3/*
%{_mandir}/man5/*
%{_mandir}/man8/*

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 1.4.5-1.m264
- Initial package for Maqui Linux 26.4