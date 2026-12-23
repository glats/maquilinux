%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 75cd2859f38e207a090cac980d76bc71e9da99d48d09703584e00585abc920fe

Name:           libXScrnSaver
Version:        1.2.4
Release:        1.m264%{?dist}
Summary:        X.Org X11 ScrnSaver extension library
License:        MIT
URL:            https://gitlab.freedesktop.org/xorg/lib/libxscrnsaver
ExclusiveArch:  x86_64
Source0:        https://www.x.org/releases/individual/lib/libXScrnSaver-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  libtool
BuildRequires:  gettext
BuildRequires:  xorg-util-macros
BuildRequires:  xorgproto
BuildRequires:  libX11-devel
BuildRequires:  libXext-devel

%description
libXScrnSaver provides the client library for the X11 Screen Saver
extension.

%package devel
Summary:        Development files for libXScrnSaver
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers, the pkg-config file and the linker file for developing against
libXScrnSaver.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n libXScrnSaver-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%files
%license COPYING
%doc README.md ChangeLog
%{multilibdir}/libXss.so.1*

%files devel
%{_includedir}/X11/extensions/scrnsaver.h
%{multilibdir}/libXss.so
%{multilibdir}/pkgconfig/xscrnsaver.pc
%{_mandir}/*

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.2.4-1.m264
- Initial package for Maqui Linux 26.4
