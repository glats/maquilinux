%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu

Name:           libgudev
Version:        238
Release:        1.m264%{?dist}
Summary:        GObject bindings for libudev
License:        LGPL-2.1-or-later
URL:            https://gitlab.gnome.org/GNOME/libgudev
ExclusiveArch:  x86_64
Source0:        https://download.gnome.org/sources/libgudev/238/libgudev-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  glib2-devel
BuildRequires:  libudev-devel

Requires:       udev

%description
libgudev provides GObject bindings for libudev device enumeration and monitoring.

%package devel
Summary:        Development files for libgudev
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libgudev.

%prep
%setup -q -n libgudev-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
meson setup build \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --sysconfdir=%{_sysconfdir} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Dtests=disabled \
    -Dintrospection=disabled \
    -Dvapi=disabled \
    -Dgtk_doc=false
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
rm -f %{buildroot}%{multilibdir}/*.la
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/libgudev-all.list
test -s %{_builddir}/libgudev-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/libgudev-all.list > %{_builddir}/libgudev-devel.list || :
grep -F -x -v -f %{_builddir}/libgudev-devel.list %{_builddir}/libgudev-all.list > %{_builddir}/libgudev-runtime.list
test -s %{_builddir}/libgudev-runtime.list

%files -f %{_builddir}/libgudev-runtime.list
%license COPYING
%doc NEWS README.md

%files devel -f %{_builddir}/libgudev-devel.list

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 238-1.m264
- Initial package for Maqui Linux 26.4
