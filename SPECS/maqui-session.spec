%global debug_package %{nil}

Name:           maqui-session
Version:        1.0
Release:        1.m264%{?dist}
Summary:        Session autostart for PipeWire and WirePlumber
License:        MIT
URL:            https://maquilinux.org
Source0:        pipewire-launcher.desktop

BuildArch:      noarch
BuildRequires:  maquilinux-macros
Requires:       pipewire
Requires:       wireplumber
Requires:       maquilinux-macros

%description
maqui-session provides an XDG autostart desktop file that launches
PipeWire and WirePlumber for each user session.

%prep
%autosetup -c -T
# Source0 is a single file, not an archive

%build
# No build step

%install
rm -rf %{buildroot}

# Install autostart desktop file
install -d -m 0755 %{buildroot}/etc/xdg/autostart
install -m 0644 %{SOURCE0} %{buildroot}/etc/xdg/autostart/pipewire-launcher.desktop

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/maqui-session-files.list

%files -f %{_builddir}/maqui-session-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.0-1.m264
- Initial Maqui Linux release with m264 tag
- XDG autostart for pipewire and wireplumber