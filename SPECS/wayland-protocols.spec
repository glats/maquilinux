%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           wayland-protocols
Version:        1.50
Release:        1.m264%{?dist}
Summary:        Wayland protocols and extensions
License:        MIT
URL:            https://wayland.freedesktop.org/
Source0:        https://gitlab.freedesktop.org/wayland/wayland-protocols/-/releases/%{version}/downloads/wayland-protocols-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  wayland
Provides:       pkgconfig(wayland-protocols) = %{version}

%description
Wayland protocols and protocol extensions complementing the Wayland core protocol.

%prep
%setup -q -n wayland-protocols-%{version}

%build
meson setup build --prefix=%{_prefix} -Dtests=false
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build

%files
%license COPYING
%doc README.md
%{_includedir}/wayland-protocols/
%{_datadir}/wayland-protocols/
%{_datadir}/pkgconfig/wayland-protocols.pc

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.50-1.m264
- Initial package for Maqui Linux 26.4