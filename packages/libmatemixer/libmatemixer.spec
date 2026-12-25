%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu

Name:           libmatemixer
Version:        1.28.0
Release:        1.m264%{?dist}
Summary:        MATE mixer library
License:        LGPL-2.0-or-later
URL:            https://mate-desktop.org/
ExclusiveArch:  x86_64
Source0:        https://github.com/mate-desktop/libmatemixer/releases/download/v%{version}/libmatemixer-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel
BuildRequires:  alsa-lib
BuildRequires:  libudev-devel

%description
libmatemixer is the mixer abstraction library of the MATE desktop with an ALSA backend.

%package devel
Summary:        Development files for libmatemixer
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libmatemixer.

%prep
%setup -q -n libmatemixer-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
./configure \
    --prefix=%{_prefix} \
    --sysconfdir=%{_sysconfdir} \
    --localstatedir=/var \
    --libdir=%{multilibdir} \
    --disable-static \
    --disable-gtk-doc \
    --disable-pulseaudio \
    --disable-oss \
    --enable-alsa \
    --enable-udev
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/libmatemixer-all.list
test -s %{_builddir}/libmatemixer-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/libmatemixer-all.list > %{_builddir}/libmatemixer-devel.list || :
grep -F -x -v -f %{_builddir}/libmatemixer-devel.list %{_builddir}/libmatemixer-all.list > %{_builddir}/libmatemixer-runtime.list
test -s %{_builddir}/libmatemixer-runtime.list

%files -f %{_builddir}/libmatemixer-runtime.list
%license COPYING
%doc NEWS README

%files devel -f %{_builddir}/libmatemixer-devel.list

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.28.0-1.m264
- Initial package for Maqui Linux 26.4
