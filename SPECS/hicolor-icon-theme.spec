%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           hicolor-icon-theme
Version:        0.18
Release:        1.m264%{?dist}
Summary:        Basic fallback icon theme
License:        GPL-2.0-or-later
URL:            https://wiki.freedesktop.org/www/Software/icon-theme/
Source0:        https://icon-theme.freedesktop.org/releases/hicolor-icon-theme-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja

%description
Default fallback icon theme for the FreeDesktop specification.

%prep
%setup -q -n hicolor-icon-theme-%{version}

%build
%meson
%meson_build

%install
%meson_install

%files
%license COPYING
%doc README.md
%{_datadir}/icons/hicolor/

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 0.18-1.m264
- Initial package for Maqui Linux 26.4