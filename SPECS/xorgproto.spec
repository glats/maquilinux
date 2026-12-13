%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           xorgproto
Version:        2026.1
Release:        1.m264%{?dist}
Summary:        X.Org protocol headers
License:        MIT
URL:            https://xorg.freedesktop.org/
Source0:        https://xorg.freedesktop.org/archive/individual/proto/xorgproto-%{version}.tar.gz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf

%description
X.Org protocol headers, combining all protocol headers into a single package.

%prep
%setup -q -n xorgproto-%{version}

%build
%meson
%meson_build

%install
%meson_install

%files
%license COPYING
%doc README.md
%{_includedir}/X11/
%{_datadir}/pkgconfig/xorgproto.pc

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2026.1-1.m264
- Initial package for Maqui Linux 26.4