%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu

Name:           libsoup2
Version:        2.74.3
Release:        1.m264%{?dist}
Summary:        HTTP client and server library, 2.x API
License:        LGPL-2.0-or-later
URL:            https://libsoup.org/
ExclusiveArch:  x86_64
Source0:        https://download.gnome.org/sources/libsoup/2.74/libsoup-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  glib2-devel
BuildRequires:  libxml2-devel
BuildRequires:  sqlite-devel
BuildRequires:  zlib-devel
BuildRequires:  brotli-devel
BuildRequires:  libpsl-devel

%description
libsoup is an HTTP client and server library for GNOME. This package provides the 2.4 API used by MATE.

%package devel
Summary:        Development files for libsoup2
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libsoup2.

%prep
%setup -q -n libsoup-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
meson setup build \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --sysconfdir=%{_sysconfdir} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Dgssapi=disabled \
    -Dntlm=disabled \
    -Dbrotli=enabled \
    -Dtls_check=false \
    -Dgnome=false \
    -Dintrospection=disabled \
    -Dvapi=disabled \
    -Dgtk_doc=false \
    -Dtests=false \
    -Dsysprof=disabled
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
rm -f %{buildroot}%{multilibdir}/*.la
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/libsoup2-all.list
test -s %{_builddir}/libsoup2-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/libsoup2-all.list > %{_builddir}/libsoup2-devel.list || :
grep -F -x -v -f %{_builddir}/libsoup2-devel.list %{_builddir}/libsoup2-all.list > %{_builddir}/libsoup2-runtime.list
test -s %{_builddir}/libsoup2-runtime.list

%files -f %{_builddir}/libsoup2-runtime.list
%license COPYING
%doc AUTHORS NEWS README

%files devel -f %{_builddir}/libsoup2-devel.list

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 2.74.3-1.m264
- Initial package for Maqui Linux 26.4
