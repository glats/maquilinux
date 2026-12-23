%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 3b0f2215578115f28e2a6aa549b35128600394304bd79d6f28b0d3b3d6f46c03

Name:           enchant2
Version:        2.2.15
Release:        1.m264%{?dist}
Summary:        Spellchecking library
License:        LGPL-2.1-or-later
URL:            https://github.com/AbiWord/enchant
ExclusiveArch:  x86_64
Source0:        https://github.com/AbiWord/enchant/releases/download/v%{version}/enchant-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  gcc-c++
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel

%description
enchant2 is a spellchecking library that loads a provider such as
hunspell, aspell or nuspell.

%package devel
Summary:        Development files for enchant2
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers, the pkg-config file and the linker file for developing against
enchant2.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n enchant-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static \
    --disable-aspell --disable-hspell --disable-voikko \
    --disable-zemberek --disable-applespell
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%files
%license COPYING.LIB
%doc AUTHORS NEWS README
%{_bindir}/enchant-2
%{_bindir}/enchant-lsmod-2
%{multilibdir}/libenchant-2.so.2*
%{_datadir}/enchant/
%{_mandir}/man1/enchant-2.1*
%{_mandir}/man1/enchant-lsmod-2.1*

%files devel
%{_includedir}/enchant-2/
%{multilibdir}/libenchant-2.so
%{multilibdir}/pkgconfig/enchant-2.pc

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 2.2.15-1.m264
- Initial package for Maqui Linux 26.4
