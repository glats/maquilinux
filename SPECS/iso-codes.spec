%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           iso-codes
Version:        4.18.0
Release:        1.m264%{?dist}
Summary:        ISO code lists and translations
License:        LGPL-2.1-or-later
URL:            https://salsa.debian.org/iso-codes-team/iso-codes
Source0:        https://deb.debian.org/debian/pool/main/i/iso-codes/iso-codes_%{version}.orig.tar.xz

BuildRequires:  python3
BuildRequires:  gettext

%description
iso-codes provides lists of various ISO standards (country, language,
currency, script, etc.) in machine-readable format and their translations.

%prep
%setup -q -n iso-codes-%{version}

%build
./configure --prefix=/usr
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install

%files
%license COPYING
%{_datadir}/xml/iso-codes/
%{_datadir}/pkgconfig/iso-codes.pc
%{_datadir}/locale/*/LC_MESSAGES/iso_*.mo
%{_datadir}/iso-codes/json/*.json

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 4.16.0-1.m264
- Initial package for Maqui Linux 26.4