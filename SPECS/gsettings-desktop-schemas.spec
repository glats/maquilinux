%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu

Name:           gsettings-desktop-schemas
Version:        49.1
Release:        1.m264%{?dist}
Summary:        GSettings desktop-wide schemas
License:        LGPL-2.1-or-later
URL:            https://gitlab.gnome.org/GNOME/gsettings-desktop-schemas
BuildArch:      noarch
Source0:        https://download.gnome.org/sources/gsettings-desktop-schemas/49/gsettings-desktop-schemas-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel

%description
gsettings-desktop-schemas contains a collection of GSettings schemas for settings shared by various components of a desktop.

%package devel
Summary:        Development files for gsettings-desktop-schemas
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against gsettings-desktop-schemas.

%prep
%setup -q -n gsettings-desktop-schemas-%{version}

%build
meson setup build \
    --prefix=%{_prefix} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Dintrospection=false
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/gsettings-desktop-schemas-all.list
test -s %{_builddir}/gsettings-desktop-schemas-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/gsettings-desktop-schemas-all.list > %{_builddir}/gsettings-desktop-schemas-devel.list || :
grep -F -x -v -f %{_builddir}/gsettings-desktop-schemas-devel.list %{_builddir}/gsettings-desktop-schemas-all.list > %{_builddir}/gsettings-desktop-schemas-runtime.list
test -s %{_builddir}/gsettings-desktop-schemas-runtime.list

%post
glib-compile-schemas %{_datadir}/glib-2.0/schemas >/dev/null 2>&1 || :

%postun
glib-compile-schemas %{_datadir}/glib-2.0/schemas >/dev/null 2>&1 || :

%files -f %{_builddir}/gsettings-desktop-schemas-runtime.list
%license COPYING
%doc NEWS README

%files devel -f %{_builddir}/gsettings-desktop-schemas-devel.list

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 49.1-1.m264
- Initial package for Maqui Linux 26.4
