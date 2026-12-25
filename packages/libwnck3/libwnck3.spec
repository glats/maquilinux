%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu

Name:           libwnck3
Version:        43.3
Release:        1.m264%{?dist}
Summary:        Window navigator construction kit for GTK 3
License:        LGPL-2.0-or-later
URL:            https://gitlab.gnome.org/GNOME/libwnck
ExclusiveArch:  x86_64
Source0:        https://download.gnome.org/sources/libwnck/43/libwnck-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel
BuildRequires:  gtk3-devel
BuildRequires:  cairo-devel
BuildRequires:  libX11-devel
BuildRequires:  libXi-devel
BuildRequires:  libXres-devel
BuildRequires:  startup-notification-devel

%description
libwnck is a library for writing pagers, tasklists and other window navigation tools for X11.

%package devel
Summary:        Development files for libwnck3
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libwnck3.

%prep
%setup -q -n libwnck-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
meson setup build \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --sysconfdir=%{_sysconfdir} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Dinstall_tools=true \
    -Dstartup_notification=enabled \
    -Dintrospection=disabled \
    -Dgtk_doc=false
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
rm -f %{buildroot}%{multilibdir}/*.la
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/libwnck3-all.list
test -s %{_builddir}/libwnck3-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/libwnck3-all.list > %{_builddir}/libwnck3-devel.list || :
grep -F -x -v -f %{_builddir}/libwnck3-devel.list %{_builddir}/libwnck3-all.list > %{_builddir}/libwnck3-runtime.list
test -s %{_builddir}/libwnck3-runtime.list

%files -f %{_builddir}/libwnck3-runtime.list
%license COPYING
%doc AUTHORS NEWS README

%files devel -f %{_builddir}/libwnck3-devel.list

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 43.3-1.m264
- Initial package for Maqui Linux 26.4
