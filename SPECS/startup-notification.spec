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

%global source0_sha256 3c391f7e930c583095045cd2d10eb73a64f085c7fde9d260f2652c7cb3cfbe4a

Name:           startup-notification
Version:        0.12
Release:        1.m264%{?dist}
Summary:        Busy cursor and startup notification library
License:        LGPL-2.0-or-later
URL:            https://www.freedesktop.org/wiki/Software/startup-notification/
Source0:        https://www.freedesktop.org/software/startup-notification/releases/startup-notification-%{version}.tar.gz

BuildRequires:  pkgconf
BuildRequires:  libX11-devel
BuildRequires:  libxcb-devel
BuildRequires:  xcb-util-devel

%description
startup-notification provides a way for programs to indicate that they are
starting up, so that the window manager can display a busy cursor.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n startup-notification-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%endif
%configure --disable-static --libdir=%{multilibdir}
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
Summary:        Development files for startup-notification
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against startup-notification.

%files devel
%license COPYING
%{_includedir}/startup-notification-1.0/
%{multilibdir}/libstartup-notification-1.so
%{multilibdir}/pkgconfig/libstartup-notification-1.0.pc
%endif

%files
%license COPYING
%doc NEWS README
%{multilibdir}/libstartup-notification-1.so.*

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 0.12-1.m264
- Build from the freedesktop.org release tarball with autotools and a pinned digest

* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 0.12-1.m264
- Initial package for Maqui Linux 26.4
