%{!?probe_version:%global probe_version 1}

Name: maqui-upgrade-probe
Version: %{probe_version}
Release: 1.m264
Summary: Maqui Linux upgrade probe for testing dnf5 upgrade
License: MIT
BuildArch: noarch
Source0: maqui-upgrade-probe-%{probe_version}.tar.gz

%description
A probe package that prints its version. Used by the upgrade drill to test
dnf5 upgrade from a snapshot repository.

%prep
%setup -q -n maqui-upgrade-probe-%{probe_version}

%build
# Nothing to build; the source is just a shell script.

%install
mkdir -p %{buildroot}/usr/share/maqui-upgrade-probe
install -m 755 probe.sh %{buildroot}/usr/share/maqui-upgrade-probe/probe.sh
echo "%{probe_version}" > %{buildroot}/usr/share/maqui-upgrade-probe/version

%files
/usr/share/maqui-upgrade-probe/probe.sh
/usr/share/maqui-upgrade-probe/version

%changelog
* Sat Dec 12 2026 Maqui Linux <dev@maquilinux.org> - 1-1.m264
- Initial probe package for upgrade drill testing