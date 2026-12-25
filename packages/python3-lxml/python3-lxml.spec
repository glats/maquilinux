%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global python3_sitelib /usr/lib/python3.14/site-packages
%global source0_sha256 cd79f3367bd74b317dda655dc8fcfa304d9eb6e4fb06b7168c5cf27f96e0cd62

Name:           python3-lxml
Version:        6.0.2
Release:        1.m264%{?dist}
Summary:        Powerful and Pythonic XML processing library
License:        BSD-3-Clause
URL:            https://lxml.de/
ExclusiveArch:  x86_64
Source0:        https://files.pythonhosted.org/packages/source/l/lxml/lxml-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  python3-devel
BuildRequires:  setuptools
BuildRequires:  libxml2-devel
BuildRequires:  libxslt-devel
BuildRequires:  zlib-devel
Requires:       python3
Requires:       libxml2
Requires:       libxslt

%description
python3-lxml is a Python binding for the libxml2 and libxslt libraries,
providing ElementTree, XPath, XSLT and HTML processing APIs.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n lxml-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
export XML2_CONFIG=%{_bindir}/xml2-config
export XSLT_CONFIG=%{_bindir}/xslt-config
python3 setup.py build --without-cython

%install
python3 setup.py install --root=%{buildroot} --prefix=%{_prefix} --skip-build --without-cython

%files
%license LICENSE.txt LICENSES.txt
%doc README.rst CHANGES.txt
%{python3_sitelib}/lxml/
%{python3_sitelib}/lxml-*.egg-info/

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 6.0.2-1.m264
- Initial package for Maqui Linux 26.4
