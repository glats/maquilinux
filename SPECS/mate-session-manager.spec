%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 22eeef743fa0d665f144419857bcac04a6b3bc26da2e7b6e7326253597e0d255

Name:           mate-session-manager
Version:        1.28.2
Release:        2.m264%{?dist}
Summary:        MATE session manager
License:        GPL-2.0-or-later
URL:            https://mate-desktop.org/
ExclusiveArch:  x86_64
Source0:        https://github.com/mate-desktop/mate-session-manager/releases/download/v%{version}/mate-session-manager-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  intltool
BuildRequires:  glib2-devel >= 2.50.0
BuildRequires:  gtk3-devel >= 3.22.0
BuildRequires:  dbus-devel
BuildRequires:  dbus-glib-devel
BuildRequires:  mate-desktop-devel >= 1.27.1
BuildRequires:  libICE-devel
BuildRequires:  libSM-devel
BuildRequires:  libX11-devel
BuildRequires:  libXext-devel
BuildRequires:  libXau-devel
BuildRequires:  libXcomposite-devel
BuildRequires:  libXrender-devel
BuildRequires:  libXtst-devel
BuildRequires:  libepoxy-devel
BuildRequires:  libcanberra-devel
BuildRequires:  elogind
Requires:       dbus

%description
mate-session-manager starts and stops the MATE session, manages the
autostart applications and provides logout, shutdown and restart.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n mate-session-manager-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static --disable-docbook-docs
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%post
glib-compile-schemas %{_datadir}/glib-2.0/schemas >/dev/null 2>&1 || :

%postun
glib-compile-schemas %{_datadir}/glib-2.0/schemas >/dev/null 2>&1 || :

%files
%license COPYING
%doc README NEWS
%{_bindir}/mate-session
%{_bindir}/mate-session-inhibit
%{_bindir}/mate-session-properties
%{_bindir}/mate-session-save
%{_bindir}/mate-wm
%{_libexecdir}/mate-session-check-accelerated
%{_libexecdir}/mate-session-check-accelerated-gl-helper
%{_libexecdir}/mate-session-check-accelerated-gles-helper
%{_datadir}/mate-session-manager/
%{_datadir}/glib-2.0/schemas/org.mate.session.gschema.xml
%{_datadir}/applications/mate-session-properties.desktop
%{_datadir}/xsessions/mate.desktop
%{_datadir}/icons/hicolor/*/apps/mate-session-properties.*
%{_mandir}/man1/mate-session*.1*
%{_mandir}/man1/mate-wm.1*
%{_datadir}/locale/*/LC_MESSAGES/mate-session-manager.mo

%changelog
* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 1.28.2-2.m264
- Use the data directory name upstream installs and glob the icon sizes.

* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.28.2-1.m264
- Initial package for Maqui Linux 26.4
