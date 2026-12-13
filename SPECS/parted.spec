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

Name:           parted
Version:        3.6
Release:        1.m264%{?dist}
Summary:        Disk partitioning tool
License:        GPL-3.0-or-later
URL:            https://www.gnu.org/software/parted/
Source0:        https://ftp.gnu.org/gnu/parted/parted-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  libuuid-devel
BuildRequires:  readline-devel
BuildRequires:  device-mapper-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libparted.so.2()(64bit)
%endif

%description
GNU Parted is a program for creating and manipulating partition tables.

%prep
%setup -q -n parted-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static --disable-debug --disable-rpath
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static --disable-debug --disable-rpath
%endif
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{_sbindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for parted
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against parted.

%files devel
%license COPYING
%{_includedir}/parted/
%{multilibdir}/libparted.so
%{multilibdir}/pkgconfig/parted.pc
%endif

%files
%license COPYING
%doc README.md
%{_bindir}/parted
%{_sbindir}/parted
%{_mandir}/man8/parted.8*
%{multilibdir}/libparted.so.2*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 3.6-1.m264
- Initial package for Maqui Linux 26.4