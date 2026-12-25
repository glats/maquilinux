%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           python3-mako
Version:        1.3.9
Release:        1.m264%{?dist}
Summary:        Mako templating engine
License:        MIT
URL:            https://www.makotemplates.org/
Source0:        https://files.pythonhosted.org/packages/62/4f/ddb1965901bc388958db9f0c991255b2c469349a741ae8c9cd8a562d70a6/mako-%{version}.tar.gz
BuildArch:      noarch
%global python3_sitelib /usr/lib/python3.14/site-packages
BuildRequires:  python3
BuildRequires:  markupsafe

%description
Mako is a template library written in Python.

%prep
%setup -q -n mako-%{version}

%build
:

%install
install -d %{buildroot}%{python3_sitelib}/mako
cp -a mako/*.py %{buildroot}%{python3_sitelib}/mako/

%files
%{python3_sitelib}/mako/

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 1.3.9-1.m264
- Initial package for Maqui Linux 26.4