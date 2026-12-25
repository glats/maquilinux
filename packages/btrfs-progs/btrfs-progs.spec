%global source0_sha256 d37b63403d25fe025704c758e6a3da0979ae50c30c5f02aa78e4410e7b346e3a
%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir %{_prefix}/lib/%{_target_cpu}-linux-gnu

Name:           btrfs-progs
Version:        7.3
Release:        1.m264%{?dist}
Summary:        Userspace utilities for the btrfs filesystem
ExclusiveArch:  x86_64

License:        GPL-2.0-only AND LGPL-3.0-or-later
URL:            https://btrfs.readthedocs.io/
Source0:        https://www.kernel.org/pub/linux/kernel/people/kdave/btrfs-progs/btrfs-progs-v%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  util-linux
BuildRequires:  e2fsprogs
BuildRequires:  udev
BuildRequires:  zlib-devel
BuildRequires:  zstd-devel
BuildRequires:  lzo-devel
BuildRequires:  linux-api-headers
Requires:       util-linux
Requires:       e2fsprogs
Requires:       zlib
Requires:       zstd
Requires:       lzo

%description
btrfs-progs provides the btrfs command, mkfs.btrfs, btrfs-convert and the
other userspace tools for creating, checking and managing btrfs
filesystems, subvolumes and snapshots, plus libbtrfs and libbtrfsutil.

%package devel
Summary:        Development files for btrfs-progs
Requires:       %{name} = %{version}-%{release}

%description devel
Headers, pkg-config metadata and the unversioned shared library symlinks
for developing against libbtrfs and libbtrfsutil.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%autosetup -n btrfs-progs-v%{version}

%build
export PKG_CONFIG_PATH=%{multilibdir}/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig
./configure \
    --prefix=%{_prefix} \
    --sbindir=%{_sbindir} \
    --libdir=%{multilibdir} \
    --disable-static \
    --disable-documentation \
    --disable-python
make %{?_smp_mflags}

%install
rm -rf %{buildroot}
make DESTDIR=%{buildroot} install

rm -f %{buildroot}%{multilibdir}/*.la

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/btrfs-progs-all.list
grep -E '^/usr/include/|/pkgconfig/|\.so$' %{_builddir}/btrfs-progs-all.list > %{_builddir}/btrfs-progs-devel.list || :
grep -vxFf %{_builddir}/btrfs-progs-devel.list %{_builddir}/btrfs-progs-all.list > %{_builddir}/btrfs-progs-runtime.list

%post
%{_sbindir}/ldconfig

%postun
%{_sbindir}/ldconfig

%files -f %{_builddir}/btrfs-progs-runtime.list
%defattr(-,root,root,-)

%files devel -f %{_builddir}/btrfs-progs-devel.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 7.3-1.m264
- Initial Maqui Linux release with m264 tag
