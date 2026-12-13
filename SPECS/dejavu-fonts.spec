%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           dejavu-fonts
Version:        2.37
Release:        1.m264%{?dist}
Summary:        DejaVu font family
License:        Bitstream Vera and DejaVu
URL:            https://dejavu-fonts.github.io/
Source0:        https://downloads.sourceforge.net/dejavu/dejavu-fonts-ttf-%{version}.tar.bz2

BuildRequires:  fontpackages-devel

%description
DejaVu font family is a font family based on the Bitstream Vera Fonts.

%prep
%setup -q -n dejavu-fonts-ttf-%{version}

%build
# No build required for fonts

%install
mkdir -p %{buildroot}%{_datadir}/fonts/dejavu
install -m 0644 ttf/*.ttf %{buildroot}%{_datadir}/fonts/dejavu/
mkdir -p %{buildroot}%{_datadir}/fontconfig/conf.avail
install -m 0644 fontconfig/*.conf %{buildroot}%{_datadir}/fontconfig/conf.avail/

%files
%license LICENSE
%doc README.md
%{_datadir}/fonts/dejavu/
%{_datadir}/fontconfig/conf.avail/

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2.37-1.m264
- Initial package for Maqui Linux 26.4