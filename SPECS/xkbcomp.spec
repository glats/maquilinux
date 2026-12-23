%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 0a288114e5f44e31987042c79aecff1ffad53a8154b8ec971c24a69a80f81f77

Name:           xkbcomp
Version:        1.4.7
Release:        1.m264%{?dist}
Summary:        XKB keymap compiler
License:        MIT
URL:            https://gitlab.freedesktop.org/xorg/app/xkbcomp
ExclusiveArch:  x86_64
Source0:        https://www.x.org/releases/individual/app/xkbcomp-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  bison
BuildRequires:  pkgconf
BuildRequires:  xorg-util-macros
BuildRequires:  xorgproto
BuildRequires:  libX11-devel
BuildRequires:  libxkbfile-devel

Requires:       xkeyboard-config

%description
xkbcomp compiles XKB keyboard descriptions into a keymap. The X server runs
it at startup to build the keyboard map, so the server cannot start without
it.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n %{name}-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --disable-static
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
find %{buildroot} -name xkbcomp.pc -delete

%files
%license COPYING
%doc ChangeLog
%{_bindir}/xkbcomp
%{_mandir}/man1/xkbcomp.1*

%changelog
* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - 1.4.7-1.m264
- Initial package for Maqui Linux 26.4; the X server needs xkbcomp to start.
