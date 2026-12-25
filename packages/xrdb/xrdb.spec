%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 c88f560243278c896ce4fc92ae5a45a2b505a316ffa427fe55b02e5d5914c4e4

Name:           xrdb
Version:        1.2.3
Release:        1.m264%{?dist}
Summary:        X resource database utility
License:        MIT
URL:            https://gitlab.freedesktop.org/xorg/app/xrdb
ExclusiveArch:  x86_64
Source0:        https://www.x.org/releases/individual/app/xrdb-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  xorg-util-macros
BuildRequires:  xorgproto
BuildRequires:  libX11-devel
BuildRequires:  libXmu-devel

Requires:       %{_bindir}/cpp

%description
xrdb loads or dumps the X server resource database, applying the
resource files used by the MATE settings daemon xrdb plugin.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n %{name}-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --disable-static
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install

%files
%license COPYING
%doc README.md ChangeLog
%{_bindir}/xrdb
%{_mandir}/man1/xrdb.1*

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.2.3-1.m264
- Initial package for Maqui Linux 26.4
