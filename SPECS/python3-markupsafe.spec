%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           python3-markupsafe
Version:        2.1.5
Release:        1.m264%{?dist}
Summary:        Safely add untrusted strings to HTML/XML markup
License:        BSD-3-Clause
URL:            https://palletsprojects.com/p/markupsafe/
Source0:        https://files.pythonhosted.org/packages/87/5b/aae44c6655f3801e81aa3eef09dbbf012431987ba564d7231722f68df02d/MarkupSafe-%{version}.tar.gz
BuildArch:      noarch
%global python3_sitelib /usr/lib/python3.14/site-packages
BuildRequires:  python3

%description
MarkupSafe implements a text object that escapes characters so it is safe to use in HTML and XML.

%prep
%setup -q -n MarkupSafe-%{version}

%build
:

%install
install -d %{buildroot}%{python3_sitelib}/markupsafe
cp -a src/markupsafe/*.py %{buildroot}%{python3_sitelib}/markupsafe/

%files
%{python3_sitelib}/markupsafe/

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 2.1.5-1.m264
- Initial package for Maqui Linux 26.4