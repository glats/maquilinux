%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           noto-fonts
Version:        20240904
Release:        1.m264%{?dist}
Summary:        Google Noto font family
License:        OFL-1.1
URL:            https://github.com/googlefonts/noto-fonts
Source0:        https://github.com/googlefonts/noto-fonts/archive/refs/tags/2024-09-04/noto-fonts-%{version}.tar.gz

BuildRequires:  fontpackages-devel

%description
Google Noto font family covering all Unicode scripts.

%prep
%setup -q -n noto-fonts-2024-09-04

%build
# No build required for fonts

%install
mkdir -p %{buildroot}%{_datadir}/fonts/noto
# Install variable fonts
find . -name "*.ttf" -o -name "*.otf" | while read font; do
    install -m 0644 "$font" %{buildroot}%{_datadir}/fonts/noto/
done
mkdir -p %{buildroot}%{_datadir}/fontconfig/conf.avail
install -m 0644 *.conf %{buildroot}%{_datadir}/fontconfig/conf.avail/ 2>/dev/null || :

%files
%license OFL.txt
%doc README.md
%{_datadir}/fonts/noto/
%{_datadir}/fontconfig/conf.avail/

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 20240904-1.m264
- Initial package for Maqui Linux 26.4