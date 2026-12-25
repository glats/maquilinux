Name:           maqui-snapshots
Version:        1.0
Release:        1.m264%{?dist}
Summary:        Maqui Linux snapshot configuration and DNF plugin actions
License:        MIT
URL:            https://maquilinux.org
BuildArch:      noarch
Requires:       snapper
Requires:       grub-btrfs
Requires:       dnf5
Requires:       libdnf5-plugin-actions
Source0:        snapper.actions
%description
This package configures snapper for root filesystem snapshots and provides
DNF5 plugin actions for automatic pre/post transaction snapshots with
GRUB menu regeneration for btrfs filesystems.
%prep
%autosetup -p0 -n %{name}-%{version}
%build
%install
mkdir -p %{buildroot}%{_sysconfdir}/dnf/libdnf5-plugins/actions.d
install -m 644 %{SOURCE0} %{buildroot}%{_sysconfdir}/dnf/libdnf5-plugins/actions.d/snapper.actions
%post
if findmnt -no FSTYPE / | grep -q btrfs; then
    snapper -c root create-config /
else
    echo "Root filesystem is not btrfs, skipping snapper configuration."
    echo "To enable snapshots, format root as btrfs and reinstall this package."
fi
%files
%config(noreplace) %{_sysconfdir}/dnf/libdnf5-plugins/actions.d/snapper.actions
# /etc/dnf/libdnf5-plugins/actions.d/snapper.actions
%changelog
* Thu Dec 12 2026 Maqui Linux <maintainers@maquilinux.org> - 1.0-1.m264
- Initial package for Maqui Linux

%global debug_package %{nil}