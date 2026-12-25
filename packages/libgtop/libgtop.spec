%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu

Name:           libgtop
Version:        2.41.3
Release:        1.m264%{?dist}
Summary:        Library for reading system and process information
License:        GPL-2.0-or-later
URL:            https://gitlab.gnome.org/GNOME/libgtop
ExclusiveArch:  x86_64
Source0:        https://download.gnome.org/sources/libgtop/2.41/libgtop-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel

%description
libgtop is a library that reads system information such as CPU, memory, process and file system data.

%package devel
Summary:        Development files for libgtop
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libgtop.

%prep
%setup -q -n libgtop-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
./configure \
    --prefix=%{_prefix} \
    --sysconfdir=%{_sysconfdir} \
    --localstatedir=/var \
    --libdir=%{multilibdir} \
    --disable-static \
    --disable-gtk-doc \
    --enable-introspection=no
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/libgtop-all.list
test -s %{_builddir}/libgtop-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/libgtop-all.list > %{_builddir}/libgtop-devel.list || :
grep -F -x -v -f %{_builddir}/libgtop-devel.list %{_builddir}/libgtop-all.list > %{_builddir}/libgtop-runtime.list
test -s %{_builddir}/libgtop-runtime.list

%files -f %{_builddir}/libgtop-runtime.list
%license COPYING
%doc AUTHORS NEWS README

%files devel -f %{_builddir}/libgtop-devel.list

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 2.41.3-1.m264
- Initial package for Maqui Linux 26.4
