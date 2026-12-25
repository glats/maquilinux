%global source0_sha256 144cbbf6bdcebfb21685950db4f0777218519df095f62f4aa392f28348110d18
%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global calamares_libsubdir lib/%{_target_cpu}-linux-gnu
%global calamares_libdir %{_prefix}/%{calamares_libsubdir}

Name:           calamares
Version:        3.4.3
Release:        7.m264%{?dist}
Summary:        Installer framework
License:        GPL-3.0-or-later
URL:            https://calamares.io/
ExclusiveArch:  x86_64
Source0:        https://codeberg.org/Calamares/calamares/releases/download/v%{version}/calamares-%{version}.tar.gz
Source1:        calamares-unpackfs.conf
Source2:        calamares-shellprocess-strip-live.conf
Source3:        calamares-services-openrc.conf
Source4:        calamares-displaymanager.conf
Source5:        calamares-settings-offline.conf
Source6:        calamares-welcome-offline.conf
Source7:        calamares-locale-offline.conf
Source8:        calamares-partition-offline.conf
Source9:        calamares-users-offline.conf
Source10:       calamares-finished-offline.conf
Source11:       calamares-dracut-offline.conf
Source12:       calamares-maqui-diskguard.py
Source13:       calamares-maqui-diskguard.desc
Source14:       calamares-bootloader.conf
Source15:       calamares-mount.conf
Source16:       calamares-fstab.conf
Source17:       calamares-grubcfg.conf
Source18:       calamares-umount.conf
Source19:       calamares-branding-maqui.desc
Source20:       calamares-maqui-logo.png
Source21:       calamares-keyboard.conf
Source22:       calamares-machineid.conf
Source23:       calamares-shellprocess-machine-id.conf
Source24:       calamares-polkit.policy

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  qt6-base-devel >= 6.5.0
BuildRequires:  qt6-declarative-devel >= 6.5.0
BuildRequires:  qt6-svg-devel >= 6.5.0
BuildRequires:  qt6-tools-devel >= 6.5.0
BuildRequires:  kpmcore-devel >= 24.01.75
BuildRequires:  kconfig-devel
BuildRequires:  ki18n-devel
BuildRequires:  kwidgetsaddons-devel
BuildRequires:  yaml-cpp-devel
BuildRequires:  libpwquality-devel
BuildRequires:  parted-devel
BuildRequires:  libxcrypt-devel
BuildRequires:  python3-devel
Requires:       python3
Requires:       squashfs-tools
Requires:       rsync
Requires:       maqui-installer
Requires:       openrc
Requires:       lightdm

%description
Calamares is an installer framework for Linux distributions.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n calamares-%{version}

%build
export PKG_CONFIG_LIBDIR="%{calamares_libdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"

cmake -B build -G Ninja \
    -DCMAKE_INSTALL_PREFIX=%{_prefix} \
    -DCMAKE_INSTALL_LIBDIR=%{calamares_libsubdir} \
    -DCMAKE_INSTALL_SYSCONFDIR=%{_sysconfdir} \
    -DCMAKE_BUILD_TYPE=Release \
    -DINSTALL_CONFIG=OFF \
    -DINSTALL_POLKIT=OFF \
    -DBUILD_TESTING=OFF \
    -DWITH_PYTHON=ON \
    -DUSE_services=openrc \
    -DSKIP_MODULES="netinstall packages"

cmake --build build -- %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install build
rm %{buildroot}%{_datadir}/applications/calamares.desktop
test ! -e %{buildroot}%{_datadir}/calamares/settings.conf
for module in unpackfs shellprocess services-openrc displaymanager bootloader mount fstab machineid locale keyboard localecfg users dracut grubcfg umount; do
    test -f "%{buildroot}%{calamares_libdir}/calamares/modules/$module/module.desc"
done
install -D -m 0644 %{SOURCE5} %{buildroot}%{_sysconfdir}/calamares/settings.conf
install -D -m 0644 %{SOURCE1} %{buildroot}%{_sysconfdir}/calamares/modules/unpackfs.conf
install -D -m 0644 %{SOURCE2} %{buildroot}%{_sysconfdir}/calamares/modules/shellprocess-strip-live.conf
install -D -m 0644 %{SOURCE3} %{buildroot}%{_sysconfdir}/calamares/modules/services-openrc.conf
install -D -m 0644 %{SOURCE4} %{buildroot}%{_sysconfdir}/calamares/modules/displaymanager.conf
install -D -m 0644 %{SOURCE6} %{buildroot}%{_sysconfdir}/calamares/modules/welcome.conf
install -D -m 0644 %{SOURCE7} %{buildroot}%{_sysconfdir}/calamares/modules/locale.conf
install -D -m 0644 %{SOURCE8} %{buildroot}%{_sysconfdir}/calamares/modules/partition.conf
install -D -m 0644 %{SOURCE9} %{buildroot}%{_sysconfdir}/calamares/modules/users.conf
install -D -m 0644 %{SOURCE10} %{buildroot}%{_sysconfdir}/calamares/modules/finished.conf
install -D -m 0644 %{SOURCE11} %{buildroot}%{_sysconfdir}/calamares/modules/dracut.conf
install -D -m 0644 %{SOURCE14} %{buildroot}%{_sysconfdir}/calamares/modules/bootloader.conf
install -D -m 0644 %{SOURCE15} %{buildroot}%{_sysconfdir}/calamares/modules/mount.conf
install -D -m 0644 %{SOURCE16} %{buildroot}%{_sysconfdir}/calamares/modules/fstab.conf
install -D -m 0644 %{SOURCE17} %{buildroot}%{_sysconfdir}/calamares/modules/grubcfg.conf
install -D -m 0644 %{SOURCE18} %{buildroot}%{_sysconfdir}/calamares/modules/umount.conf
install -D -m 0644 %{SOURCE21} %{buildroot}%{_sysconfdir}/calamares/modules/keyboard.conf
install -D -m 0644 %{SOURCE22} %{buildroot}%{_sysconfdir}/calamares/modules/machineid.conf
install -D -m 0644 %{SOURCE23} %{buildroot}%{_sysconfdir}/calamares/modules/shellprocess-machine-id.conf
install -D -m 0644 %{SOURCE19} %{buildroot}%{_datadir}/calamares/branding/maqui/branding.desc
install -D -m 0644 %{SOURCE20} %{buildroot}%{_datadir}/calamares/branding/maqui/calamares-maqui-logo.png
install -D -m 0644 %{SOURCE13} %{buildroot}%{calamares_libdir}/calamares/modules/maqui-diskguard/module.desc
install -D -m 0644 %{SOURCE12} %{buildroot}%{calamares_libdir}/calamares/modules/maqui-diskguard/main.py
install -D -m 0644 %{SOURCE24} %{buildroot}%{_datadir}/polkit-1/actions/io.calamares.calamares.policy

%files
%license LICENSES/
%doc README.md
%{_bindir}/calamares
%{calamares_libdir}/libcalamares*.so*
%{calamares_libdir}/calamares/
%{calamares_libdir}/cmake/Calamares/
%{_includedir}/libcalamares/
%{_datadir}/calamares/
%{_datadir}/icons/hicolor/scalable/apps/calamares.svg
%{_mandir}/man8/calamares.8*
%{_datadir}/locale/*/LC_MESSAGES/calamares-python.mo
%{_datadir}/polkit-1/actions/io.calamares.calamares.policy
%dir %{_sysconfdir}/calamares
%dir %{_sysconfdir}/calamares/modules
%config(noreplace) %{_sysconfdir}/calamares/settings.conf
%config(noreplace) %{_sysconfdir}/calamares/modules/*.conf
%{calamares_libdir}/calamares/modules/maqui-diskguard/

%changelog
* Thu Dec 24 2026 Maqui Linux <info@maquilinux.org> - 3.4.3-7.m264
- Ship the calamares polkit action. The spec builds with -DINSTALL_POLKIT=OFF, so no .policy annotated /usr/bin/calamares and pkexec stripped DISPLAY and XAUTHORITY, which made the installer exit with "could not connect to display".

* Thu Dec 24 2026 Maqui Linux <info@maquilinux.org> - 3.4.3-6.m264
- Re-enable dbus and elogind on the installed system. The live overlay enables them and --strip-live-files removes those links, so only lightdm (and NetworkManager) were put back and the installed desktop had no bus and no session manager.
- Enable only services whose init script actually exists, and treat every re-enable as mandatory so a silent skip cannot ship again.

* Thu Dec 24 2026 Maqui Linux <info@maquilinux.org> - 3.4.3-5.m264
- Generate the machine ID with dbus tooling only. systemd is not in Maqui, so systemd: true made systemd-machine-id-setup fail and aborted the install at 14/29.
- Create /etc/machine-id before the machineid job and link /var/lib/dbus/machine-id to it.
- Disable dhcpcd on the installed system so NetworkManager is the only network manager.

* Thu Dec 24 2026 Maqui Linux <info@maquilinux.org> - 3.4.3-4.m264
- Ship bootloader.conf; without it the bootloader job refused to install GRUB on EFI and the installed system did not boot.
- Ship mount.conf, fstab.conf, grubcfg.conf and umount.conf, and regenerate the initramfs for every kernel in the target.
- Add the Maqui branding component and point settings.conf at it.

* Thu Dec 24 2026 Maqui Linux <info@maquilinux.org> - 3.4.3-3.m264
- Drop the maqui.install_target_serial cmdline requirement from the disk guard. The live media cannot know the target serial in advance, so the guard now accepts the single blank disk its other checks identify.

* Sun Dec 20 2026 Maqui Linux <info@maquilinux.org> - 3.4.3-2.m264
- Ship the offline settings.conf, per-module configs and the maqui-diskguard job

* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 3.4.3-1.m264
- Initial package for Maqui Linux 26.4