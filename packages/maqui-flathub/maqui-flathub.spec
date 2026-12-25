Name:           maqui-flathub
Version:        1.0
Release:        1.m264%{?dist}
Summary:        Maqui Linux Flathub repository configuration
License:        MIT
URL:            https://maquilinux.org
BuildArch:      noarch
Requires:       flatpak
%description
This package configures the Flathub remote repository for Flatpak on Maqui Linux.
It adds the Flathub repository system-wide if it doesn't already exist.
%prep
%build
%install
%post
flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo || :
%files
# No files to install - configuration is done in %post
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 1.0-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}