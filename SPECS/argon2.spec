%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir %{_prefix}/lib/%{_target_cpu}-linux-gnu

Name:           argon2
Version:        20190702
Release:        1.m264%{?dist}
Summary:        Argon2 password hashing library and command line tool
ExclusiveArch:  x86_64

%if "%{_target_cpu}" == "x86_64"
Provides:       libargon2.so.1()(64bit)
%endif

License:        Apache-2.0 OR CC0-1.0
URL:            https://github.com/P-H-C/phc-winner-argon2
Source0:        https://github.com/P-H-C/phc-winner-argon2/archive/refs/tags/%{version}/argon2-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make

%description
Argon2 is the winner of the Password Hashing Competition. This package
ships the reference library and the argon2 command line tool. cryptsetup
uses it for the LUKS2 key derivation function.

%package devel
Summary:        Development files for argon2
Requires:       %{name} = %{version}-%{release}

%description devel
Headers, pkg-config metadata and the unversioned shared library symlink
for developing against libargon2.

%prep
%autosetup -n phc-winner-argon2-%{version}

%build
make %{?_smp_mflags} \
    OPTTARGET=x86-64 \
    PREFIX=%{_prefix} \
    LIBRARY_REL=lib/%{_target_cpu}-linux-gnu

%install
rm -rf %{buildroot}
make install \
    DESTDIR=%{buildroot} \
    OPTTARGET=x86-64 \
    PREFIX=%{_prefix} \
    LIBRARY_REL=lib/%{_target_cpu}-linux-gnu

rm -f %{buildroot}%{multilibdir}/libargon2.a

%post
%{_sbindir}/ldconfig

%postun
%{_sbindir}/ldconfig

%files
%defattr(-,root,root,-)
%license LICENSE
%{_bindir}/argon2
%{multilibdir}/libargon2.so.*

%files devel
%defattr(-,root,root,-)
%{_includedir}/argon2.h
%{multilibdir}/libargon2.so
%{multilibdir}/pkgconfig/libargon2.pc

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 20190702-1.m264
- Initial Maqui Linux release with m264 tag
