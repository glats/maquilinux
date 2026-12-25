%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 b75734ccf602540dedb4068bec206adcb508a4c003725e117ae8f994d92d8ece

Name:           udisks2
Version:        2.10.1
Release:        2.m264%{?dist}
Summary:        Disk management service
License:        GPL-2.0-or-later AND LGPL-2.1-or-later
URL:            https://github.com/storaged-project/udisks
ExclusiveArch:  x86_64
Source0:        https://github.com/storaged-project/udisks/releases/download/udisks-%{version}/udisks-%{version}.tar.bz2

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel >= 2.68
BuildRequires:  polkit-devel
BuildRequires:  libgudev-devel
BuildRequires:  libblockdev-devel >= 3.0
BuildRequires:  libatasmart-devel
BuildRequires:  util-linux
BuildRequires:  udev
BuildRequires:  kmod
Requires:       polkit
Requires:       libblockdev

%description
udisks2 provides the org.freedesktop.UDisks2 D-Bus service for querying
and manipulating storage devices.

%package devel
Summary:        Development files for udisks2
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers, the pkg-config file and the linker file for developing against
libudisks2.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n udisks-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static --enable-daemon \
    --disable-man --disable-gtk-doc --disable-introspection \
    --enable-fhs-media
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%files
%license COPYING
%doc README.md NEWS
%{_libexecdir}/udisks2/udisksd
%{multilibdir}/libudisks2.so.*
%{_bindir}/udisksctl
%{_sbindir}/umount.udisks2
%{_datadir}/dbus-1/system-services/org.freedesktop.UDisks2.service
%{_datadir}/dbus-1/system.d/org.freedesktop.UDisks2.conf
%{_datadir}/polkit-1/actions/org.freedesktop.UDisks2.policy
%{_datadir}/bash-completion/completions/udisksctl
%{_datadir}/zsh/site-functions/_udisks2
%{_sysconfdir}/udisks2/udisks2.conf
%{_sysconfdir}/udisks2/mount_options.conf.example
%{_prefix}/lib/udev/rules.d/80-udisks2.rules
%{_datadir}/locale/*/LC_MESSAGES/udisks2.mo
%{_datadir}/gtk-doc/html/udisks2/

%files devel
%{_includedir}/udisks2/
%{multilibdir}/libudisks2.so
%{multilibdir}/pkgconfig/udisks2.pc

%changelog
* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 2.10.1-2.m264
- Match the files upstream installs: the sample mount options file, the udev
  rules under /usr/lib/udev/rules.d, and no /usr/share/udisks2 tree.

* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 2.10.1-1.m264
- Initial package for Maqui Linux 26.4
