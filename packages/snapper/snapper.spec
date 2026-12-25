Name:           snapper
Version:        0.14.0
Release:        1.m264%{?dist}
Summary:        Tool for managing btrfs and LVM snapshots
License:        GPL-2.0-or-later
URL:            https://github.com/openSUSE/snapper
Source0:        https://github.com/openSUSE/snapper/releases/download/v%{version}/snapper-%{version}.tar.xz
BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(libxml-2.0)
BuildRequires:  pkgconfig(libjson-glib-1.0)
BuildRequires:  pkgconfig(libbtrfs)
BuildRequires:  pkgconfig(liblvm2app)
BuildRequires:  pkgconfig(libsystemd)
BuildRequires:  pkgconfig(libacl)
BuildRequires:  pkgconfig(libcrypto)
BuildRequires:  pkgconfig(libdbus-1)
BuildRequires:  pkgconfig(liblzo2)
BuildRequires:  pkgconfig(libzstd)
BuildRequires:  pkgconfig(libmount)
BuildRequires:  pkgconfig(libselinux)
BuildRequires:  pkgconfig(libpcre2-8)
BuildRequires:  pkgconfig(libpcre2-posix)
BuildRequires:  python3-devel
BuildRequires:  perl-devel
BuildRequires:  lua-devel
%description
Snapper is a tool for managing filesystem snapshots. It supports btrfs and
LVM thin-provisioned snapshots, and provides a command-line interface and
a D-Bus interface for creating, deleting, and comparing snapshots.
%package libs
Summary:        Snapper shared libraries
%description libs
Shared libraries for Snapper.
%package devel
Summary:        Development files for snapper
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       pkgconfig
%description devel
Development files for snapper including headers and pkgconfig files.
%package python3
Summary:        Python3 bindings for snapper
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       python3
%description python3
Python3 bindings for snapper.
%package perl
Summary:        Perl bindings for snapper
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       perl
%description perl
Perl bindings for snapper.
%prep
%autosetup -p1
%build
%meson \
    -Dlvm=enabled \
    -Dbtrfs=enabled \
    -Dsystemd=enabled \
    -Ddbus=enabled \
    -Dpython=enabled \
    -Dperl=enabled \
    -Dlua=enabled \
    -Ddocumentation=false \
    -Dman=true
%meson_build
%install
%meson_install
%files
%license COPYING
%doc README.md
%{_bindir}/snapper
%{_sbindir}/snapper
%{_libdir}/libsnappy*.so.*
%{_libexecdir}/snapper/*
%{_mandir}/man8/snapper*.8*
%dir %{_sysconfdir}/snapper
%dir %{_sysconfdir}/snapper/configs
%config(noreplace) %{_sysconfdir}/snapper/config-templates/*
%{_datadir}/dbus-1/system-services/org.opensuse.Snapper.service
%{_datadir}/polkit-1/actions/org.opensuse.snapper.policy
%files libs
%{_libdir}/libsnappy*.so.*
%files devel
%{_includedir}/snapper
%{_libdir}/libsnappy*.so
%{_libdir}/pkgconfig/snapper.pc
%files python3
%{_libdir}/python3.*/site-packages/snapper*
%files perl
%{_libdir}/perl5/*/auto/Snapper
%{_libdir}/perl5/*/Snapper.pm
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 0.14.0-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}