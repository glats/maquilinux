Name:           bubblewrap
Version:        0.12.0
Release:        1.m264%{?dist}
Summary:        Unprivileged sandboxing tool
License:        LGPL-2.0-or-later
URL:            https://github.com/containers/bubblewrap
Source0:        https://github.com/containers/bubblewrap/releases/download/v%{version}/bubblewrap-%{version}.tar.xz
BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(libcap)
BuildRequires:  pkgconfig(libselinux)
BuildRequires:  pkgconfig(libsystemd)
%description
bubblewrap is a setuid implementation of user namespaces and other
unprivileged sandboxing features. It allows unprivileged users to run
containers and other sandboxed workloads.
%prep
%autosetup -p1
%build
%meson
%meson_build
%install
%meson_install
%files
%license COPYING
%doc README.md
%{_bindir}/bwrap
%{_mandir}/man1/bwrap.1*
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 0.12.0-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}