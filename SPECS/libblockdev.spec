%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 a5cb33a53ff5969067982704f45399d02555fdb2313ed0c56eac9555397dc2db

Name:           libblockdev
Version:        3.1.1
Release:        1.m264%{?dist}
Summary:        A library for low-level block device operations
License:        LGPL-2.1-or-later
URL:            https://github.com/storaged-project/libblockdev
ExclusiveArch:  x86_64
Source0:        https://github.com/storaged-project/libblockdev/releases/download/3.1.1-1/libblockdev-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel
BuildRequires:  udev
BuildRequires:  kmod
BuildRequires:  cryptsetup-devel
BuildRequires:  util-linux
BuildRequires:  e2fsprogs
BuildRequires:  keyutils-devel

%description
libblockdev is a library supporting low-level operations on block
devices through a set of plugins. This build provides the core, utils,
fs, part, loop, swap, mdraid, crypto and nvme plugins.

%package devel
Summary:        Development files for libblockdev
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers, the pkg-config files and the linker files for developing
against libblockdev.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n libblockdev-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static \
    --without-gtk-doc --without-python3 --without-tools --without-escrow --without-s390 \
    --with-btrfs=no --with-lvm=no --with-lvm_dbus=no --with-mpath=no --with-dm=no --with-nvdimm=no
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%files
%license LICENSE
%doc README.md
%{multilibdir}/libbd_*.so.*
%{multilibdir}/libblockdev.so.*
%config(noreplace) %{_sysconfdir}/libblockdev/

%files devel
%{_includedir}/blockdev/
%{multilibdir}/libbd_*.so
%{multilibdir}/libblockdev.so
%{multilibdir}/pkgconfig/blockdev.pc
%{multilibdir}/pkgconfig/blockdev-utils.pc

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 3.1.1-1.m264
- Initial package for Maqui Linux 26.4
