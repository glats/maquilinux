%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu

Name:           libmatekbd
Version:        1.28.0
Release:        1.m264%{?dist}
Summary:        MATE keyboard configuration library
License:        LGPL-2.0-or-later
URL:            https://mate-desktop.org/
ExclusiveArch:  x86_64
Source0:        https://github.com/mate-desktop/libmatekbd/releases/download/v%{version}/libmatekbd-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel
BuildRequires:  gtk3-devel
BuildRequires:  libxklavier-devel
BuildRequires:  libX11-devel
BuildRequires:  libxml2

%description
libmatekbd provides the keyboard layout configuration and indicator library used by the MATE desktop.

%package devel
Summary:        Development files for libmatekbd
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libmatekbd.

%prep
%setup -q -n libmatekbd-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
./configure \
    --prefix=%{_prefix} \
    --sysconfdir=%{_sysconfdir} \
    --localstatedir=/var \
    --libdir=%{multilibdir} \
    --disable-static \
    --disable-tests \
    --disable-schemas-compile \
    --enable-introspection=no
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/libmatekbd-all.list
test -s %{_builddir}/libmatekbd-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/libmatekbd-all.list > %{_builddir}/libmatekbd-devel.list || :
grep -F -x -v -f %{_builddir}/libmatekbd-devel.list %{_builddir}/libmatekbd-all.list > %{_builddir}/libmatekbd-runtime.list
test -s %{_builddir}/libmatekbd-runtime.list

%post
glib-compile-schemas %{_datadir}/glib-2.0/schemas >/dev/null 2>&1 || :

%postun
glib-compile-schemas %{_datadir}/glib-2.0/schemas >/dev/null 2>&1 || :

%files -f %{_builddir}/libmatekbd-runtime.list
%license COPYING
%doc NEWS README

%files devel -f %{_builddir}/libmatekbd-devel.list

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.28.0-1.m264
- Initial package for Maqui Linux 26.4
