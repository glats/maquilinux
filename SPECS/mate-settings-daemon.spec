%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 4ed7cdadaaa4c99efffc0282b8411703bb76e072c41c4b57989f8c5b40611a3a

Name:           mate-settings-daemon
Version:        1.28.0
Release:        2.m264%{?dist}
Summary:        MATE settings daemon
License:        GPL-2.0-or-later
URL:            https://mate-desktop.org/
ExclusiveArch:  x86_64
Source0:        https://github.com/mate-desktop/mate-settings-daemon/releases/download/v%{version}/mate-settings-daemon-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  gcc-c++
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel >= 2.58.0
BuildRequires:  gtk3-devel >= 3.22.0
BuildRequires:  mate-desktop-devel >= 1.27.1
BuildRequires:  libmatekbd-devel >= 1.17.0
BuildRequires:  libxklavier-devel >= 5.2
BuildRequires:  libmatemixer-devel >= 1.10.0
BuildRequires:  libnotify-devel >= 0.7.0
BuildRequires:  at-spi2-core-devel
BuildRequires:  fontconfig-devel
BuildRequires:  libX11-devel
BuildRequires:  libXext-devel
BuildRequires:  libXi-devel
BuildRequires:  dconf-devel >= 0.13.4
BuildRequires:  polkit-devel
BuildRequires:  libcanberra-devel
BuildRequires:  linux-api-headers

Requires:       dbus
Requires:       gsettings-desktop-schemas
Requires:       %{_bindir}/xrdb

%description
The mate-settings-daemon package contains the MATE settings daemon, which
handles various system settings such as theme, font, keyboard, mouse, etc.

%package devel
Summary:        MATE settings daemon plugin development files
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       glib2-devel

%description devel
The public plugin header and pkg-config metadata for the MATE settings daemon.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n mate-settings-daemon-%{version}
sed -i 's/^Requires: glib-2\.0 dbus-1 dbus-glib-1$/Requires: gobject-2.0 gmodule-2.0/' data/mate-settings-daemon.pc.in

%build
# at-spi2-core 2.38 declares the device listener callback as taking
# const AtspiDeviceEvent *, while this MATE release still expects the
# non-const form used by 2.40 and later.
sed -i 's/^on_key_press_event (AtspiDeviceEvent \*event,/on_key_press_event (const AtspiDeviceEvent *event,/' \
    plugins/a11y-keyboard/msd-a11y-keyboard-atspi.c
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static --disable-maintainer-mode \
    --with-libnotify --with-libatspi --with-libcanberra --with-libmatemixer \
    --enable-polkit --enable-rfkill --disable-smartcard-support
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/mate-settings-daemon/*.la

%files
%license COPYING
%doc README NEWS
%{_libexecdir}/mate-settings-daemon
%{_libexecdir}/msd-datetime-mechanism
%{_libexecdir}/msd-locate-pointer
%{multilibdir}/mate-settings-daemon/
%{_datadir}/dbus-1/services/org.mate.SettingsDaemon.service
%{_datadir}/dbus-1/system-services/org.mate.SettingsDaemon.DateTimeMechanism.service
%{_datadir}/dbus-1/system.d/org.mate.SettingsDaemon.DateTimeMechanism.conf
%{_datadir}/glib-2.0/schemas/org.mate.SettingsDaemon.plugins*.gschema.xml
%{_datadir}/glib-2.0/schemas/org.mate.applications-at.gschema.xml
%{_datadir}/glib-2.0/schemas/org.mate.font-rendering.gschema.xml
%{_datadir}/glib-2.0/schemas/org.mate.peripherals-*.gschema.xml
%{_datadir}/icons/hicolor/*/apps/msd-xrandr.*
%{_datadir}/locale/*/LC_MESSAGES/mate-settings-daemon.mo
%{_datadir}/mate-control-center/keybindings/50-accessibility.xml
%{_datadir}/mate-settings-daemon/
%{_datadir}/polkit-1/actions/org.mate.settingsdaemon.datetimemechanism.policy
%{_mandir}/man1/mate-settings-daemon.1*
%{_mandir}/man1/msd-datetime-mechanism.1*
%{_mandir}/man1/msd-locate-pointer.1*
%{_prefix}/lib/udev/rules.d/61-mate-settings-daemon-rfkill.rules
%dir %{_sysconfdir}/mate-settings-daemon/
%dir %{_sysconfdir}/mate-settings-daemon/xrandr/
%dir %{_sysconfdir}/xrdb/
%config(noreplace) %{_sysconfdir}/xrdb/*.ad
%config(noreplace) %{_sysconfdir}/xdg/autostart/mate-settings-daemon.desktop

%files devel
%{_includedir}/mate-settings-daemon/
%{multilibdir}/pkgconfig/mate-settings-daemon.pc

%changelog
* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 1.28.0-2.m264
- Disable the optional smartcard plugin: it is the only consumer of NSS and
  Maqui Linux does not ship that stack yet.

* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.28.0-1.m264
- Build the verified Autotools release and package its plugins, helpers and development files

* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 1.28.0-1.m264
- Initial package for Maqui Linux 26.4