%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu

Name:           gvfs
Version:        1.58.5
Release:        1.m264%{?dist}
Summary:        Virtual file system for GIO
License:        LGPL-2.0-or-later
URL:            https://wiki.gnome.org/Projects/gvfs
ExclusiveArch:  x86_64
Source0:        https://download.gnome.org/sources/gvfs/1.58/gvfs-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel
BuildRequires:  dbus-devel
BuildRequires:  gsettings-desktop-schemas-devel
BuildRequires:  libxml2-devel
Requires:       dbus
Requires:       gsettings-desktop-schemas

%description
gvfs is the GIO virtual file system layer. This build provides the trash, recent, network, archive and FUSE backends.

%prep
%setup -q -n gvfs-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
meson setup build \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --sysconfdir=%{_sysconfdir} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Dsystemduserunitdir=no \
    -Dtmpfilesdir=no \
    -Dadmin=false \
    -Dafc=false \
    -Dafp=false \
    -Darchive=false \
    -Dburn=false \
    -Dcdda=false \
    -Ddnssd=false \
    -Dgoa=false \
    -Dgoogle=false \
    -Dgphoto2=false \
    -Dhttp=false \
    -Dmtp=false \
    -Dnfs=false \
    -Donedrive=false \
    -Dsftp=false \
    -Dsmb=false \
    -Dudisks2=false \
    -Dwsdd=false \
    -Dbluray=false \
    -Dfuse=false \
    -Dgcr=false \
    -Dgcrypt=false \
    -Dgudev=false \
    -Dkeyring=false \
    -Dlogind=false \
    -Dlibusb=false \
    -Dman=false \
    -Dinstalled_tests=false \
    -Dunit_tests=false
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
rm -f %{buildroot}%{multilibdir}/*.la
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/gvfs-all.list
test -s %{_builddir}/gvfs-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/gvfs-all.list > %{_builddir}/gvfs-devel.list || :
grep -F -x -v -f %{_builddir}/gvfs-devel.list %{_builddir}/gvfs-all.list > %{_builddir}/gvfs-runtime.list
test -s %{_builddir}/gvfs-runtime.list

%post
glib-compile-schemas %{_datadir}/glib-2.0/schemas >/dev/null 2>&1 || :

%postun
glib-compile-schemas %{_datadir}/glib-2.0/schemas >/dev/null 2>&1 || :

%files -f %{_builddir}/gvfs-runtime.list
%license COPYING
%doc NEWS README.md

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.58.5-1.m264
- Initial package for Maqui Linux 26.4
