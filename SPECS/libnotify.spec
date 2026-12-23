%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 4be15202ec4184fce1ac15997ece5530d2be32fe9573875aeb10e3b573858748

Name:           libnotify
Version:        0.8.7
Release:        1.m264%{?dist}
Summary:        Desktop notification library
License:        LGPL-2.1-or-later
URL:            https://gitlab.gnome.org/GNOME/libnotify
ExclusiveArch:  x86_64
Source0:        https://download.gnome.org/sources/libnotify/0.8/libnotify-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  glib2-devel
BuildRequires:  gdk-pixbuf-devel

%description
libnotify implements the desktop notifications specification client API and ships the notify-send tool.

%package devel
Summary:        Development files for libnotify
Requires:       %{name}%{?_isa} = %{version}-%{release}
Requires:       glib2-devel
Requires:       gdk-pixbuf-devel
Requires:       pkgconf

%description devel
Headers and libraries for developing against libnotify.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n libnotify-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
meson setup build \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --sysconfdir=%{_sysconfdir} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Dtests=false \
    -Dintrospection=disabled \
    -Dman=false \
    -Dgtk_doc=false \
    -Ddocbook_docs=disabled
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
rm -f %{buildroot}%{multilibdir}/*.la
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/libnotify-all.list
test -s %{_builddir}/libnotify-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/libnotify-all.list > %{_builddir}/libnotify-devel.list || :
grep -F -x -v -f %{_builddir}/libnotify-devel.list %{_builddir}/libnotify-all.list > %{_builddir}/libnotify-runtime.list
test -s %{_builddir}/libnotify-runtime.list

%files -f %{_builddir}/libnotify-runtime.list
%license COPYING
%doc AUTHORS NEWS README.md

%files devel -f %{_builddir}/libnotify-devel.list

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 0.8.7-1.m264
- Initial package for Maqui Linux 26.4
