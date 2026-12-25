%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu

Name:           libexif
Version:        0.6.26
Release:        1.m264%{?dist}
Summary:        Library for EXIF image metadata
License:        LGPL-2.1-or-later
URL:            https://libexif.github.io/
ExclusiveArch:  x86_64
Source0:        https://github.com/libexif/libexif/releases/download/v%{version}/libexif-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext

%description
libexif is a library for parsing, editing and saving EXIF metadata in image files.

%package devel
Summary:        Development files for libexif
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libexif.

%prep
%setup -q -n libexif-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
./configure \
    --prefix=%{_prefix} \
    --sysconfdir=%{_sysconfdir} \
    --localstatedir=/var \
    --libdir=%{multilibdir} \
    --disable-static \
    --disable-docs
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/libexif-all.list
test -s %{_builddir}/libexif-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/libexif-all.list > %{_builddir}/libexif-devel.list || :
grep -F -x -v -f %{_builddir}/libexif-devel.list %{_builddir}/libexif-all.list > %{_builddir}/libexif-runtime.list
test -s %{_builddir}/libexif-runtime.list

%files -f %{_builddir}/libexif-runtime.list
%license COPYING
%doc AUTHORS NEWS README

%files devel -f %{_builddir}/libexif-devel.list

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 0.6.26-1.m264
- Initial package for Maqui Linux 26.4
