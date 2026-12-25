%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           maqui-zram
Version:        1.0
Release:        1.m264%{?dist}
Summary:        Compressed RAM swap service for OpenRC
BuildArch:      noarch

License:        MIT
URL:            https://maquilinux.org
Source0:        maqui-zram.initd
Source1:        maqui-zram.confd

BuildRequires:  maquilinux-macros
Requires:       openrc
Requires:       util-linux
Requires:       kmod

%description
maqui-zram is an OpenRC service that creates a zstd compressed zram swap
device sized as a percentage of MemTotal (ZRAM_PERCENT in
/etc/conf.d/maqui-zram, 50 by default) and activates it with priority 100.
The installer decides whether to enable the service.

%prep

%build

%install
rm -rf %{buildroot}
install -D -m 0755 %{SOURCE0} %{buildroot}%{_sysconfdir}/init.d/maqui-zram
install -D -m 0644 %{SOURCE1} %{buildroot}%{_sysconfdir}/conf.d/maqui-zram

%preun
%maqui_service_disable maqui-zram boot

%postun
%maqui_service_restart maqui-zram

%files
%defattr(-,root,root,-)
/etc/init.d/maqui-zram
%config(noreplace) /etc/conf.d/maqui-zram

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.0-1.m264
- Initial Maqui Linux release with m264 tag
