# SPECS/maquilinux-macros.spec
%global debug_package %{nil}

Name:           maquilinux-macros
Version:        26.4
Release:        1.m264%{?dist}
Summary:        Maqui Linux RPM macros for service management
BuildArch:      noarch
License:        MIT
URL:            https://maquilinux.org
Source0:        macros.maquilinux-service
Source1:        macros.maquilinux-build
Source2:        pkgconfig.attr

%description
RPM scriptlet macros for managing OpenRC services. Provides
%maqui_service_enable, %maqui_service_disable and %maqui_service_restart so
that spec files do not call rc-update or rc-service directly. A fork that
adopts a different init system replaces the shipped macro file rather than
editing every spec.

%prep
# Nothing to prep -- all sources are static files

%build
# Nothing to build -- static file package

%install
rm -rf %{buildroot}

install -Dm644 %{SOURCE0} %{buildroot}%{_rpmconfigdir}/macros.d/macros.maquilinux-service
install -Dm644 %{SOURCE1} %{buildroot}%{_rpmconfigdir}/macros.d/macros.maquilinux-build
install -Dm644 %{SOURCE2} %{buildroot}%{_rpmconfigdir}/fileattrs/pkgconfig.attr

%files
%defattr(-,root,root)
%{_rpmconfigdir}/macros.d/macros.maquilinux-service
%{_rpmconfigdir}/macros.d/macros.maquilinux-build
%{_rpmconfigdir}/fileattrs/pkgconfig.attr

%changelog
* Tue Nov 11 2026 Maqui Linux <info@maquilinux.org> - 26.4-1.m264
- Add OpenRC service-management scriptlet macros
