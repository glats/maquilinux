%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 61f0ea345f63d28ab2ff0dc352c22271661b66bf09642db3a4049ac9dbdb0f8d

Name:           libatasmart
Version:        0.19
Release:        2.m264%{?dist}
Summary:        ATA S.M.A.R.T. disk health monitoring library
License:        LGPL-2.1-or-later
URL:            https://gitlab.freedesktop.org/landing/libatasmart
ExclusiveArch:  x86_64
Source0:        https://deb.debian.org/debian/pool/main/liba/libatasmart/libatasmart_%{version}.orig.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  libudev-devel
BuildRequires:  libtool

%description
libatasmart is a lean library for reading and parsing the S.M.A.R.T. data
of ATA hard disks.

%package devel
Summary:        Development files for libatasmart
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers, the pkg-config file and the linker file for developing against
libatasmart.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n libatasmart-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static --disable-gtk-doc
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%files
%license LGPL
%{_docdir}/libatasmart
%{_sbindir}/skdump
%{_sbindir}/sktest
%{multilibdir}/libatasmart.so.4*

%files devel
%{_includedir}/atasmart.h
%{_datadir}/vala/vapi/atasmart.vapi
%{multilibdir}/libatasmart.so
%{multilibdir}/pkgconfig/libatasmart.pc

%changelog
* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 0.19-2.m264
- Install skdump and sktest from %{_sbindir}, where upstream places them.

* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 0.19-1.m264
- Initial package for Maqui Linux 26.4
