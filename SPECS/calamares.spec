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

Name:           calamares
Version:        3.4.3
Release:        1.m264%{?dist}
Summary:        Installer framework
License:        GPL-3.0-or-later
URL:            https://calamares.io/
Source0:        https://github.com/calamares/calamares/releases/download/v%{version}/calamares-%{version}.tar.gz
Source1:        calamares/settings.conf
Source2:        calamares/unpackfs.conf
Source3:        calamares/partition.conf
Source4:        calamares/packages.conf
Source5:        calamares/netinstall.yaml
Source6:        calamares/shellprocess.conf
Source7:        calamares/services-openrc.conf
Source8:        calamares/displaymanager.conf
Source9:        calamares/bootloader.conf

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  qt6-base-devel
BuildRequires:  qt6-declarative-devel
BuildRequires:  qt6-svg-devel
BuildRequires:  kpmcore-devel
BuildRequires:  yaml-cpp-devel
BuildRequires:  polkit-qt-1-devel
BuildRequires:  libpwquality-devel
BuildRequires:  libparted-devel
BuildRequires:  boost-devel

%description
Calamares is an installer framework for Linux distributions.

%prep
%setup -q -n calamares-%{version}
cp %{SOURCE1} src/modules/welcome/main.py 2>/dev/null || :
# Install calamares config files
mkdir -p %{buildroot}%{_sysconfdir}/calamares/modules
cp %{SOURCE1} %{buildroot}%{_sysconfdir}/calamares/settings.conf
cp %{SOURCE2} %{buildroot}%{_sysconfdir}/calamares/modules/unpackfs.conf
cp %{SOURCE3} %{buildroot}%{_sysconfdir}/calamares/modules/partition.conf
cp %{SOURCE4} %{buildroot}%{_sysconfdir}/calamares/modules/packages.conf
cp %{SOURCE5} %{buildroot}%{_sysconfdir}/calamares/modules/netinstall.yaml
cp %{SOURCE6} %{buildroot}%{_sysconfdir}/calamares/modules/shellprocess.conf
cp %{SOURCE7} %{buildroot}%{_sysconfdir}/calamares/modules/services-openrc.conf
cp %{SOURCE8} %{buildroot}%{_sysconfdir}/calamares/modules/displaymanager.conf
cp %{SOURCE9} %{buildroot}%{_sysconfdir}/calamares/modules/bootloader.conf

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
    -DINSTALL_CONFIG=ON \
    -DBUILD_TESTING=OFF \
    -DWITH_PYTHONQT=OFF \
    -DWITH_APPSTREAM=OFF

cmake --build build -- %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install build

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
rm -rf %{buildroot}%{_datadir}/calamares
%endif

%files
%license LICENSE
%doc README.md
%{_bindir}/calamares*
%{_libdir}/calamares/
%{_datadir}/calamares/
%{_sysconfdir}/calamares/

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 3.4.3-1.m264
- Initial package for Maqui Linux 26.4