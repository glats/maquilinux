%global source0_sha256 350a1dd0a8ed6a2c9c183cff2a21f394299e968fcc6ae2e8c93c565dae604ae8

%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir %{_prefix}/lib/%{_target_cpu}-linux-gnu

Name:           mate-polkit
Version:        1.28.1
Release:        2.m264%{?dist}
Summary:        PolicyKit authentication agent for the MATE desktop
License:        GPL-2.0-or-later
URL:            https://mate-desktop.org
ExclusiveArch:  x86_64
Source0:        https://github.com/mate-desktop/mate-polkit/releases/download/v%{version}/mate-polkit-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel >= 2.50
BuildRequires:  gtk3-devel >= 3.22
BuildRequires:  polkit-devel >= 0.97

Requires:       polkit

%description
mate-polkit provides the PolicyKit authentication agent used by the MATE
desktop to prompt for credentials when privileged actions are requested.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n mate-polkit-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
meson setup build \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --libexecdir=%{_prefix}/libexec \
    --sysconfdir=%{_sysconfdir} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Daccountsservice=false \
    -Dappindicator=no
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
cd %{buildroot}
test -x %{buildroot}%{_prefix}/libexec/polkit-mate-authentication-agent-1
test -f %{buildroot}%{_sysconfdir}/xdg/autostart/polkit-mate-authentication-agent-1.desktop
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/mate-polkit-files.list
test -s %{_builddir}/mate-polkit-files.list

%files -f %{_builddir}/mate-polkit-files.list
%license COPYING
%doc AUTHORS NEWS README

%changelog
* Thu Dec 24 2026 Maqui Linux <info@maquilinux.org> - 1.28.1-2.m264
- Fail the build unless the agent and its XDG autostart entry are installed, so a MATE session cannot ship without a polkit authentication agent.

* Tue Dec 22 2026 Maqui Linux <info@maquilinux.org> - 1.28.1-1.m264
- Initial package for Maqui Linux 26.4
