%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global source0_sha256 6b9a7cd29a12bb95598f5750e8763cee78836a1a207f85b74d8b3275b27e87ca

Name:           itstool
Version:        2.0.7
Release:        1.m264%{?dist}
Summary:        ITS-based XML translation tool
License:        GPL-3.0-or-later
URL:            https://itstool.org/
BuildArch:      noarch
Source0:        https://files.itstool.org/itstool/itstool-%{version}.tar.bz2

BuildRequires:  make
BuildRequires:  python3
BuildRequires:  python3-libxml2

Requires:       python3
Requires:       python3-libxml2

%description
ITS Tool allows you to translate your XML documents with PO files, using
rules from the W3C Internationalization Tag Set (ITS) to determine what
to translate and how to separate it into PO file messages.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n itstool-%{version}

%build
%configure PYTHON=%{_bindir}/python3
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install

%files
%license COPYING COPYING.GPL3
%doc NEWS
%{_bindir}/itstool
%{_datadir}/itstool/
%{_mandir}/man1/itstool.1*

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 2.0.7-1.m264
- Initial package for Maqui Linux 26.4
