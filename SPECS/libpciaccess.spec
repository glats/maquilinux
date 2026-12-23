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

Name:           libpciaccess
Version:        0.19
Release:        2.m264%{?dist}
Summary:        Generic PCI access library
License:        MIT
URL:            https://gitlab.freedesktop.org/xorg/lib/libpciaccess
Source0:        https://xorg.freedesktop.org/archive/individual/lib/libpciaccess-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  xorgproto

%if "%{_target_cpu}" == "x86_64"
Provides:       libpciaccess.so.0()(64bit)
%endif

%description
Generic PCI access library.

%prep
%setup -q -n libpciaccess-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%endif
meson setup build --prefix=/usr --libdir=%{multilibdir} --buildtype=release --wrap-mode=nofallback
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for libpciaccess
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libpciaccess.

%files devel
%license COPYING
%{_includedir}/pciaccess.h
%{multilibdir}/libpciaccess.so
%{multilibdir}/pkgconfig/pciaccess.pc
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libpciaccess.so.0*

%changelog
* Tue Dec 22 2026 Maqui Linux <info@maquilinux.org> - 0.19-2.m264
- Rebuild so pkgconfig() Provides are generated
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 0.19-1.m264
- Initial package for Maqui Linux 26.4