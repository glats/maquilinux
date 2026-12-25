%global source0_sha256 c9edd15f2eeeea63232f3e669a48e992c7be9aff57ee22672ac31f5eca1609a6
%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir %{_prefix}/lib/%{_target_cpu}-linux-gnu
%global efivar_make ENABLE_DOCS=0 PREFIX=%{_prefix} LIBDIR=%{multilibdir} ERRORS= OPTIMIZE=-O2 DEBUGINFO=

Name:           efivar
Version:        39
Release:        1.m264%{?dist}
Summary:        Tools and libraries to manipulate EFI variables
ExclusiveArch:  x86_64

%if "%{_target_cpu}" == "x86_64"
Provides:       libefivar.so.1()(64bit)
Provides:       libefiboot.so.1()(64bit)
Provides:       libefisec.so.1()(64bit)
%endif

License:        LGPL-2.1-or-later
URL:            https://github.com/rhboot/efivar
Source0:        https://github.com/rhboot/efivar/archive/refs/tags/%{version}/efivar-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf

%description
efivar provides the libefivar, libefiboot and libefisec libraries and the
efivar and efisecdb tools for reading and writing EFI variables through
efivarfs. efibootmgr builds on top of it.

%package devel
Summary:        Development files for efivar
Requires:       %{name} = %{version}-%{release}

%description devel
Headers, pkg-config metadata and the unversioned shared library symlinks
for developing against libefivar, libefiboot and libefisec.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%autosetup -n efivar-%{version}

%build
make %{?_smp_mflags} %{efivar_make}

%install
rm -rf %{buildroot}
make install DESTDIR=%{buildroot} %{efivar_make}

%post
%{_sbindir}/ldconfig

%postun
%{_sbindir}/ldconfig

%files
%defattr(-,root,root,-)
%license COPYING
%{_bindir}/efivar
%{_bindir}/efisecdb
%{multilibdir}/libefivar.so.*
%{multilibdir}/libefiboot.so.*
%{multilibdir}/libefisec.so.*

%files devel
%defattr(-,root,root,-)
%{_includedir}/efivar
%{multilibdir}/libefivar.so
%{multilibdir}/libefiboot.so
%{multilibdir}/libefisec.so
%{multilibdir}/pkgconfig/efivar.pc
%{multilibdir}/pkgconfig/efiboot.pc
%{multilibdir}/pkgconfig/efisec.pc

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 39-1.m264
- Initial Maqui Linux release with m264 tag
