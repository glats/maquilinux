%global source0_sha256 fa9ca4d13871dd122f61258a80d01751d603b4d3ee14095d65453b4e846e17d7

%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           dejavu-fonts
Version:        2.37
Release:        2.m264%{?dist}
Summary:        DejaVu TrueType fonts
License:        Bitstream Vera and Public Domain
URL:            https://dejavu-fonts.github.io/)
BuildArch:      noarch
Source0:        https://github.com/dejavu-fonts/dejavu-fonts/releases/download/version_2_37/dejavu-fonts-ttf-2.37.tar.bz2

Requires:       fontconfig

%description
DejaVu TrueType fonts family.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n dejavu-fonts-ttf-%{version}

%build
:

%install
mkdir -p %{buildroot}%{_datadir}/fonts/dejavu
mkdir -p %{buildroot}%{_datadir}/fontconfig/conf.avail
install -pm 0644 ttf/*.ttf %{buildroot}%{_datadir}/fonts/dejavu/
install -pm 0644 fontconfig/*.conf %{buildroot}%{_datadir}/fontconfig/conf.avail/

%post
if [ -x /usr/bin/fc-cache ]; then
    /usr/bin/fc-cache -s -f %{_datadir}/fonts/dejavu || :
fi

%postun
if [ -x /usr/bin/fc-cache ]; then
    /usr/bin/fc-cache -s -f %{_datadir}/fonts/dejavu || :
fi

%files
%license LICENSE
%doc README.md
%{_datadir}/fonts/dejavu/*.ttf
%{_datadir}/fontconfig/conf.avail/*.conf

%changelog
* Wed Dec 23 2026 Juan Cuzmar <juan@maquilinux.org> - 2.37-2.m264
- Rebuild dejavu-fonts 2.37 noarch with sha256 check
