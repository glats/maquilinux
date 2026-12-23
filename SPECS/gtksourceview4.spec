%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu

Name:           gtksourceview4
Version:        4.8.4
Release:        1.m264%{?dist}
Summary:        Source code editing widget for GTK 3
License:        LGPL-2.1-or-later
URL:            https://gitlab.gnome.org/GNOME/gtksourceview
ExclusiveArch:  x86_64
Source0:        https://download.gnome.org/sources/gtksourceview/4.8/gtksourceview-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  gobject-introspection-devel
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel
BuildRequires:  gtk3-devel
BuildRequires:  libxml2-devel
BuildRequires:  fribidi-devel

%description
GtkSourceView is a GTK 3 text widget that extends GtkTextView with syntax highlighting and other source editing features.

%package devel
Summary:        Development files for gtksourceview4
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against gtksourceview4.

%prep
%setup -q -n gtksourceview-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
meson setup build \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --sysconfdir=%{_sysconfdir} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Dglade_catalog=false \
    -Dinstall_tests=false \
    -Dgir=true \
    -Dvapi=false \
    -Dgtk_doc=false
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
rm -f %{buildroot}%{multilibdir}/*.la
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/gtksourceview4-all.list
test -s %{_builddir}/gtksourceview4-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|%{multilibdir}/girepository-1.0/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/gtksourceview4-all.list > %{_builddir}/gtksourceview4-devel.list || :
grep -F -x -v -f %{_builddir}/gtksourceview4-devel.list %{_builddir}/gtksourceview4-all.list > %{_builddir}/gtksourceview4-runtime.list
test -s %{_builddir}/gtksourceview4-runtime.list

%files -f %{_builddir}/gtksourceview4-runtime.list
%license COPYING
%doc NEWS README.md

%files devel -f %{_builddir}/gtksourceview4-devel.list

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 4.8.4-1.m264
- Initial package for Maqui Linux 26.4
