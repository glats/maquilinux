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

Name:           kpmcore
Version:        26.08.3
Release:        1.m264%{?dist}
Summary:        KDE Partition Manager core library
License:        GPL-3.0-or-later
URL:            https://invent.kde.org/partitionmanager/kpmcore
Source0:        https://download.kde.org/stable/kpmcore/%{version}/kpmcore-%{version}.tar.xz

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  qt6-base-devel
BuildRequires:  parted-devel
BuildRequires:  kconfig-devel
BuildRequires:  kcoreaddons-devel
BuildRequires:  ki18n-devel
BuildRequires:  kiconv-devel
BuildRequires:  polkit-qt-1-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libkpmcore.so.16()(64bit)
%endif

%description
KDE Partition Manager core library (kpmcore) provides partition management functionality.

%prep
%setup -q -n kpmcore-%{version}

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
    -DBUILD_TESTING=OFF

cmake --build build -- %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install build

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
rm -rf %{buildroot}%{_datadir}/kpmcore
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for kpmcore
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against kpmcore.

%files devel
%license COPYING
%{_includedir}/kpmcore/
%{multilibdir}/libkpmcore.so
%{multilibdir}/pkgconfig/kpmcore.pc
%{multilibdir}/cmake/KPMcore/
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libkpmcore.so.16*
%{_datadir}/kpmcore/
%{_datadir}/polkit-1/

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 26.08.3-1.m264
- Initial package for Maqui Linux 26.4