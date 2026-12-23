%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 a73e9d3d14bbd7d9d5c79c6d470bf136e94c76d89ce2dfbc384945ad9467d8d0

Name:           libnvme
Version:        1.17
Release:        1.m264%{?dist}
Summary:        Linux NVMe and NVMe over Fabrics support library
License:        LGPL-2.1-or-later
URL:            https://github.com/linux-nvme/libnvme
ExclusiveArch:  x86_64
Source0:        https://github.com/linux-nvme/libnvme/archive/refs/tags/v%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf

%description
libnvme provides a library for the Linux NVMe and NVMe over Fabrics
kernel interfaces.

%package devel
Summary:        Development files for libnvme
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers, the pkg-config file and the linker file for developing against
libnvme.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n libnvme-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
rm -rf build
meson setup build --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Dversion-tag=v%{version} \
    -Ddocs=false \
    -Ddocs-build=false \
    -Dexamples=false \
    -Dtests=false \
    -Dpython=disabled \
    -Dopenssl=disabled \
    -Djson-c=disabled \
    -Dlibdbus=disabled \
    -Dkeyutils=disabled \
    -Dliburing=disabled
ninja -C build %{?_smp_mflags}

%install
DESTDIR=%{buildroot} ninja -C build install
rm -f %{buildroot}%{_libdir}/*.la

%files
%license COPYING
%doc README.md
%{multilibdir}/libnvme.so.*
%{multilibdir}/libnvme-mi.so.*

%files devel
%{_includedir}/libnvme.h
%{_includedir}/libnvme-mi.h
%{_includedir}/nvme/
%{multilibdir}/libnvme.so
%{multilibdir}/libnvme-mi.so
%{multilibdir}/pkgconfig/libnvme.pc
%{multilibdir}/pkgconfig/libnvme-mi.pc

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.17-1.m264
- Initial package for Maqui Linux 26.4
