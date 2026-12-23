%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 238be150b1653080ce139971330fd36d3a26595e0d6a040a2c030bf3d2005bcd

Name:           yelp-xsl
Version:        42.1
Release:        1.m264%{?dist}
Summary:        XSLT stylesheets for the Yelp help browser
License:        GPL-2.0-or-later AND LGPL-2.1-or-later AND BSD-3-Clause
URL:            https://gitlab.gnome.org/GNOME/yelp-xsl
BuildArch:      noarch
Source0:        https://download.gnome.org/sources/yelp-xsl/42/yelp-xsl-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  itstool

%description
yelp-xsl provides the XSLT stylesheets and JavaScript files used to
render Mallard, DocBook and man pages in the Yelp help browser.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n yelp-xsl-%{version}

%build
%configure --disable-doc
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install

%files
%license COPYING COPYING.GPL COPYING.LGPL
%doc AUTHORS NEWS README.md
%{_datadir}/yelp-xsl/
%{_datadir}/pkgconfig/yelp-xsl.pc

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 42.1-1.m264
- Initial package for Maqui Linux 26.4
