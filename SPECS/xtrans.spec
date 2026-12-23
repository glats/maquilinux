%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           xtrans
Version:        1.6.0
Release:        1.m264%{?dist}
Summary:        X.Org X11 network transport layer headers
License:        MIT
URL:            https://gitlab.freedesktop.org/xorg/lib/libxtrans
BuildArch:      noarch
Source0:        https://xorg.freedesktop.org/archive/individual/lib/xtrans-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  xorg-util-macros

%description
xtrans provides the X Network Transport layer source files shared by the
X.Org libraries and servers.

%prep
%setup -q -n xtrans-%{version}

%build
%configure --disable-docs
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install

%files
%license COPYING
%{_includedir}/X11/Xtrans/
%{_datadir}/aclocal/xtrans.m4
%{_datadir}/pkgconfig/xtrans.pc
%{_mandir}/*

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.6.0-1.m264
- Initial package for Maqui Linux 26.4
