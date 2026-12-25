%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           python3-pyyaml
Version:        6.0.2
Release:        1.m264%{?dist}
Summary:        YAML parser and emitter for Python
License:        MIT
URL:            https://pyyaml.org/
Source0:        https://files.pythonhosted.org/packages/54/ed/79a089b6be93607fa5cdaedf301d7dfb23af5f25c398d5ead2525b063e17/pyyaml-%{version}.tar.gz
BuildArch:      noarch
%global python3_sitelib /usr/lib/python3.14/site-packages
BuildRequires:  python3
Requires:       python3
Provides:       python3dist(pyyaml) = %{version}

%description
PyYAML is a YAML parser and emitter for Python. This build is pure Python
and does not use libyaml.

%prep
%setup -q -n pyyaml-%{version}

%build
:

%install
install -d %{buildroot}%{python3_sitelib}/yaml %{buildroot}%{python3_sitelib}/_yaml
cp -a lib/yaml/*.py %{buildroot}%{python3_sitelib}/yaml/
cp -a lib/_yaml/*.py %{buildroot}%{python3_sitelib}/_yaml/

%files
%license LICENSE
%{python3_sitelib}/yaml/
%{python3_sitelib}/_yaml/

%changelog
* Tue Dec 22 2026 Maqui Linux <info@maquilinux.org> - 6.0.2-1.m264
- Initial pure Python package for Maqui Linux 26.4
