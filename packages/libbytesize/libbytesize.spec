%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 1f6ce157750ed1201ce83edd3c23d997a615c7da30f9a0e5bb44635f66768d81

Name:           libbytesize
Version:        2.11
Release:        1.m264%{?dist}
Summary:        A tiny library for working with byte sizes
License:        LGPL-2.1-or-later
URL:            https://github.com/storaged-project/libbytesize
ExclusiveArch:  x86_64
Source0:        https://github.com/storaged-project/libbytesize/releases/download/%{version}/libbytesize-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel
BuildRequires:  pcre2-devel

%description
libbytesize is a library that facilitates the common operations with
byte sizes and human readable strings.

%package devel
Summary:        Development files for libbytesize
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers, the pkg-config file and the linker file for developing against
libbytesize.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n libbytesize-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static --without-python3 --without-gtk-doc --without-tools
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%files
%license LICENSE
%doc README.md
%{multilibdir}/libbytesize.so.1*
%{_datadir}/locale/*/LC_MESSAGES/libbytesize.mo

%files devel
%{_includedir}/bytesize/
%{multilibdir}/libbytesize.so
%{multilibdir}/pkgconfig/bytesize.pc

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 2.11-1.m264
- Initial package for Maqui Linux 26.4
