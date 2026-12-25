%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 e3f3d4487e2883800770ed5899ed111bdc4ba7056af34a255c4c46ad8a2486f3

Name:           dbus-glib
Version:        0.116
Release:        1.m264%{?dist}
Summary:        GLib bindings for the D-Bus message bus
License:        AFL-2.1 AND GPL-2.0-or-later
URL:            https://www.freedesktop.org/wiki/Software/DBusBindings/
ExclusiveArch:  x86_64
Source0:        https://dbus.freedesktop.org/releases/dbus-glib/dbus-glib-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel
BuildRequires:  dbus-devel
BuildRequires:  expat-devel
BuildRequires:  libxml2

%description
dbus-glib provides the GLib bindings for D-Bus, including the
dbus-binding-tool code generator.

%package devel
Summary:        Development files for dbus-glib
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers, the pkg-config file and the linker file for developing against
dbus-glib.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n dbus-glib-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static --disable-gtk-doc --disable-tests
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%files
%license COPYING
%doc AUTHORS NEWS README
%{_bindir}/dbus-binding-tool
%{multilibdir}/libdbus-glib-1.so.2*
%{_mandir}/man1/dbus-binding-tool.1*
%{_datadir}/gtk-doc/html/dbus-glib/

%files devel
%{_includedir}/dbus-1.0/dbus/
%{multilibdir}/libdbus-glib-1.so
%{multilibdir}/pkgconfig/dbus-glib-1.pc

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 0.112-1.m264
- Initial package for Maqui Linux 26.4
