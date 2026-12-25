%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu

Name:           libmateweather
Version:        1.28.2
Release:        1.m264%{?dist}
Summary:        MATE weather library
License:        GPL-2.0-or-later
URL:            https://mate-desktop.org/
ExclusiveArch:  x86_64
Source0:        https://github.com/mate-desktop/libmateweather/releases/download/v%{version}/libmateweather-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel
BuildRequires:  gtk3-devel
BuildRequires:  libxml2-devel
BuildRequires:  libsoup2-devel
BuildRequires:  tzdata

%description
libmateweather provides weather data access and location databases for the MATE desktop.

%package devel
Summary:        Development files for libmateweather
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libmateweather.

%prep
%setup -q -n libmateweather-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
./configure \
    --prefix=%{_prefix} \
    --sysconfdir=%{_sysconfdir} \
    --localstatedir=/var \
    --libdir=%{multilibdir} \
    --disable-static \
    --disable-gtk-doc \
    --disable-schemas-compile \
    --disable-icon-update \
    --with-zoneinfo-dir=/usr/share/zoneinfo
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/libmateweather-all.list
test -s %{_builddir}/libmateweather-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/libmateweather-all.list > %{_builddir}/libmateweather-devel.list || :
grep -F -x -v -f %{_builddir}/libmateweather-devel.list %{_builddir}/libmateweather-all.list > %{_builddir}/libmateweather-runtime.list
test -s %{_builddir}/libmateweather-runtime.list

%post
glib-compile-schemas %{_datadir}/glib-2.0/schemas >/dev/null 2>&1 || :

%postun
glib-compile-schemas %{_datadir}/glib-2.0/schemas >/dev/null 2>&1 || :

%files -f %{_builddir}/libmateweather-runtime.list
%license COPYING
%doc NEWS README

%files devel -f %{_builddir}/libmateweather-devel.list

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.28.2-1.m264
- Initial package for Maqui Linux 26.4
