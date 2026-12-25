%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global source0_sha256 3e496a4020d4145b99fd508a25fa09336a503a4e8900028421e72c6a4b11f905

Name:           yelp-tools
Version:        42.1
Release:        1.m264%{?dist}
Summary:        Tools for building Yelp documentation
License:        GPL-2.0-or-later
URL:            https://gitlab.gnome.org/GNOME/yelp-tools
BuildArch:      noarch
Source0:        https://download.gnome.org/sources/yelp-tools/42/yelp-tools-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  itstool
BuildRequires:  libxml2
BuildRequires:  libxslt
BuildRequires:  yelp-xsl >= 3.38.0
BuildRequires:  python3
BuildRequires:  python3-lxml
Requires:       itstool
Requires:       libxslt
Requires:       yelp-xsl >= 3.38.0
Requires:       python3-lxml

%description
yelp-tools provides the yelp-build, yelp-check and yelp-new scripts and
the yelp.m4 autoconf macros used to build Yelp help documentation.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n yelp-tools-%{version}

%build
meson setup build --prefix=%{_prefix} --buildtype=release --wrap-mode=nofallback -Dhelp=false
ninja -C build %{?_smp_mflags}

%install
DESTDIR=%{buildroot} ninja -C build install

%files
%license COPYING COPYING.GPL
%doc AUTHORS NEWS README.md
%{_bindir}/yelp-build
%{_bindir}/yelp-check
%{_bindir}/yelp-new
%{_datadir}/aclocal/yelp.m4
%{_datadir}/yelp-tools/

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 42.1-1.m264
- Initial package for Maqui Linux 26.4
