%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 297cb9c2cccd8e8617623d1a3e8415b4530b8e5a893e3527bbfd1edd13237b4c

Name:           libpeas
Version:        1.36.0
Release:        1.m264%{?dist}
Summary:        GObject plugin engine
License:        LGPL-2.1-or-later
URL:            https://gitlab.gnome.org/GNOME/libpeas
ExclusiveArch:  x86_64
Source0:        https://download.gnome.org/sources/libpeas/1.36/libpeas-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel >= 2.44.0
BuildRequires:  gtk3-devel
BuildRequires:  gobject-introspection-devel

%description
libpeas is a GObject based plugin engine, used by applications to load
plugins written in C or in a scripting language.

%package devel
Summary:        Development files for libpeas
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers, the pkg-config files and the linker files for developing
against libpeas.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n libpeas-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
meson setup build --prefix=%{_prefix} --libdir=%{multilibdir} --buildtype=release --wrap-mode=nofallback -Dpython3=false -Dlua51=false -Ddemos=false -Dgtk_doc=false -Dglade_catalog=false -Dvapi=false
ninja -C build %{?_smp_mflags}

%install
DESTDIR=%{buildroot} ninja -C build install
rm -f %{buildroot}%{multilibdir}/*.la

%files
%license COPYING
%doc NEWS
%{multilibdir}/libpeas-1.0.so.0*
%{multilibdir}/libpeas-gtk-1.0.so.0*
%{_datadir}/locale/*/LC_MESSAGES/libpeas-1.0.mo
%{_datadir}/icons/hicolor/*/actions/libpeas-plugin.*

%files devel
%{_includedir}/libpeas-1.0/
%{multilibdir}/libpeas-1.0.so
%{multilibdir}/libpeas-gtk-1.0.so
%{multilibdir}/pkgconfig/libpeas-1.0.pc
%{multilibdir}/pkgconfig/libpeas-gtk-1.0.pc
%{_datadir}/gir-1.0/Peas-1.0.gir
%{_datadir}/gir-1.0/PeasGtk-1.0.gir
%{multilibdir}/girepository-1.0/Peas-1.0.typelib
%{multilibdir}/girepository-1.0/PeasGtk-1.0.typelib

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.36.0-1.m264
- Initial package for Maqui Linux 26.4
