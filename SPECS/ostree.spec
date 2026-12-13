Name:           ostree
Version:        2024.8
Release:        1.m264%{?dist}
Summary:        Tool for managing bootable, immutable, versioned filesystem trees
License:        LGPL-2.0-or-later
URL:            https://ostreedev.github.io/ostree/
Source0:        https://github.com/ostreedev/ostree/releases/download/v%{version}/libostree-%{version}.tar.xz
BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(glib-2.0)
BuildRequires:  pkgconfig(gio-2.0)
BuildRequires:  pkgconfig(gpgme)
BuildRequires:  pkgconfig(libsoup-3.0)
BuildRequires:  pkgconfig(libarchive)
BuildRequires:  pkgconfig(libcurl)
BuildRequires:  pkgconfig(libmount)
BuildRequires:  pkgconfig(libselinux)
BuildRequires:  pkgconfig(libsystemd)
BuildRequires:  pkgconfig(xz)
BuildRequires:  pkgconfig(zlib)
BuildRequires:  pkgconfig(zstd)
BuildRequires:  openssl-devel
BuildRequires:  python3-devel
%description
OSTree is a tool for managing bootable, immutable, versioned filesystem trees.
It combines a git-like model for committing and downloading with a filesystem
layer for deploying trees, and a daemon for managing deployments.
%package libs
Summary:        OSTree shared libraries
%description libs
Shared libraries for OSTree.
%package devel
Summary:        Development files for ostree
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       pkgconfig
%description devel
Development files for ostree including headers and pkgconfig files.
%prep
%autosetup -p1 -n libostree-%{version}
%build
%meson \
    -Dbuiltin-grub2-mkconfig=true \
    -Dbuiltin-grub2-mkconfig-path=%{_sbindir}/grub2-mkconfig \
    -Dbuiltin-grub2-editenv-path=%{_bindir}/grub2-editenv \
    -Dlibmount=enabled \
    -Dselinux=enabled \
    -Dlibarchive=enabled \
    -Dsoup=enabled \
    -Dgpgme=enabled \
    -Dopenssl=enabled \
    -Dpython=enabled \
    -Ddocumentation=false \
    -Dman=true
%meson_build
%install
%meson_install
%files
%license COPYING
%doc README.md
%{_bindir}/ostree
%{_libdir}/libostree-1.so.*
%{_libexecdir}/ostree-*
%{_mandir}/man1/ostree.1*
%{_mandir}/man5/ostree*.5*
%dir %{_sysconfdir}/ostree
%dir %{_sysconfdir}/ostree/remotes.d
%files libs
%{_libdir}/libostree-1.so.*
%files devel
%{_includedir}/ostree-1
%{_libdir}/libostree-1.so
%{_libdir}/pkgconfig/libostree-1.pc
%{_mandir}/man3/ostree*.3*
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 2024.8-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}