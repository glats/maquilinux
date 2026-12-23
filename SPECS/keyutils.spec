%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 a61d5706136ae4c05bd48f86186bcfdbd88dd8bd5107e3e195c924cfc1b39bb4

Name:           keyutils
Version:        1.6.3
Release:        1.m264%{?dist}
Summary:        Linux kernel key management utilities
License:        GPL-2.0-or-later AND LGPL-2.1-or-later
URL:            https://git.kernel.org/pub/scm/linux/kernel/git/dhowells/keyutils.git
ExclusiveArch:  x86_64
Source0:        https://git.kernel.org/pub/scm/linux/kernel/git/dhowells/keyutils.git/snapshot/keyutils-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make

%description
keyutils provides the keyctl tools and the libkeyutils library used to
manipulate the Linux kernel key management facility.

%package devel
Summary:        Development files for keyutils
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers, the pkg-config file and the linker file for developing against
libkeyutils.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n keyutils-%{version}

%build
make %{?_smp_mflags} \
    CFLAGS="%{optflags}" \
    PREFIX=%{_prefix} \
    LIBDIR=%{multilibdir} \
    USRLIBDIR=%{multilibdir} \
    INCLUDEDIR=%{_includedir} \
    BINDIR=%{_bindir} \
    SBINDIR=%{_sbindir} \
    ETCDIR=%{_sysconfdir} \
    MANDIR=%{_mandir} \
    SHAREDIR=%{_datadir}/keyutils

%install
make DESTDIR=%{buildroot} install \
    PREFIX=%{_prefix} \
    LIBDIR=%{multilibdir} \
    USRLIBDIR=%{multilibdir} \
    INCLUDEDIR=%{_includedir} \
    BINDIR=%{_bindir} \
    SBINDIR=%{_sbindir} \
    ETCDIR=%{_sysconfdir} \
    MANDIR=%{_mandir} \
    SHAREDIR=%{_datadir}/keyutils
rm -f %{buildroot}%{multilibdir}/libkeyutils.a

%files
%license LICENCE.GPL LICENCE.LGPL
%doc README
%{_bindir}/keyctl
%{_sbindir}/request-key
%{_sbindir}/key.dns_resolver
%{_datadir}/keyutils/
%config(noreplace) %{_sysconfdir}/request-key.conf
%dir %{_sysconfdir}/request-key.d
%{multilibdir}/libkeyutils.so.*
%{_mandir}/man1/keyctl.1*
%{_mandir}/man3/keyctl*.3*
%{_mandir}/man3/find_key_by_type_and_name.3*
%{_mandir}/man3/recursive_key_scan.3*
%{_mandir}/man3/recursive_session_key_scan.3*
%{_mandir}/man5/key.dns_resolver.conf.5*
%{_mandir}/man5/request-key.conf.5*
%{_mandir}/man7/*
%{_mandir}/man8/key.dns_resolver.8*
%{_mandir}/man8/request-key.8*

%files devel
%{_includedir}/keyutils.h
%{multilibdir}/libkeyutils.so
%{multilibdir}/pkgconfig/libkeyutils.pc

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.6.3-1.m264
- Initial package for Maqui Linux 26.4
