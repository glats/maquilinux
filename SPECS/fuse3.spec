Name:           fuse3
Version:        3.16.2
Release:        1.m264%{?dist}
Summary:        Filesystem in Userspace (FUSE) 3.x
License:        GPL-2.0-or-later AND LGPL-2.1-or-later
URL:            https://github.com/libfuse/libfuse
Source0:        https://github.com/libfuse/libfuse/releases/download/fuse-%{version}/fuse-%{version}.tar.xz
BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(glib-2.0)
BuildRequires:  pkgconfig(libmount)
BuildRequires:  pkgconfig(libselinux)
%description
FUSE (Filesystem in Userspace) is a simple interface for userspace programs
to export a virtual filesystem to the Linux kernel. FUSE 3.x is the modern
version with improved API and performance.
%package devel
Summary:        Development files for fuse3
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       pkgconfig
%description devel
Development files for fuse3 including headers and pkgconfig files.
%prep
%autosetup -p1 -n fuse-%{version}
%build
%meson \
    -Dexamples=false \
    -Dudevdir=%{_prefix}/lib/udev/rules.d
%meson_build
%install
%meson_install
%files
%license COPYING*
%doc README.md
%{_bindir}/fusermount3
%{_bindir}/mount.fuse3
%{_libdir}/libfuse3.so.*
%{_libdir}/libfuse3.so.*-gtk
%dir %{_libdir}/fuse3
%{_mandir}/man1/fusermount3.1*
%{_mandir}/man8/mount.fuse3.8*
%files devel
%{_includedir}/fuse3
%{_libdir}/libfuse3.so
%{_libdir}/pkgconfig/fuse3.pc
%{_mandir}/man3/fuse3.3*
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 3.16.2-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}