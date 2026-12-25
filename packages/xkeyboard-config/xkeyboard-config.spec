%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           xkeyboard-config
Version:        2.48
Release:        1.m264%{?dist}
Summary:        X Keyboard Configuration Database
License:        MIT
URL:            https://gitlab.freedesktop.org/xkeyboard-config/xkeyboard-config
Source0:        xkeyboard-config-%{version}.tar.gz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  xorgproto
BuildRequires:  libxslt

%description
X Keyboard Configuration Database providing keyboard layouts and models.

%prep
%setup -q -n xkeyboard-config-xkeyboard-config-%{version}

%build
%meson
%meson_build

%install
%meson_install

%files
%license COPYING
%doc README.md
%{_datadir}/xkeyboard-config-2/
%{_datadir}/X11/xkb
%{_datadir}/locale/*/LC_MESSAGES/xkeyboard-config*.mo
%{_mandir}/man7/xkeyboard-config*.7
%{_datadir}/pkgconfig/xkeyboard-config*.pc

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2.48-1.m264
- Initial package for Maqui Linux 26.4