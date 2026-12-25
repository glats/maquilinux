%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           xorg-util-macros
Version:        1.20.1
Release:        1.m264%{?dist}
Summary:        X.Org Autotools Macros
License:        MIT
URL:            https://gitlab.freedesktop.org/xorg/util/macros
Source0:        https://www.x.org/releases/individual/util/util-macros-%{version}.tar.xz

BuildRequires:  pkgconf

%description
X.Org X11 autoconf macros.

%prep
%setup -q -n util-macros-%{version}

%build
%configure --disable-static

%install
make DESTDIR=%{buildroot} install

%files
%license COPYING
%{_datadir}/aclocal/xorg-macros.m4
%{_datadir}/pkgconfig/xorg-macros.pc
%{_datadir}/util-macros/INSTALL

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 1.20.1-1.m264
- Initial package for Maqui Linux 26.4