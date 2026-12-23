%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu

Name:           libcanberra
Version:        0.30
Release:        1.m264%{?dist}
Summary:        Event sound library for desktop applications
License:        LGPL-2.1-or-later
URL:            https://0pointer.de/lennart/projects/libcanberra/
ExclusiveArch:  x86_64
Source0:        https://0pointer.de/lennart/projects/libcanberra/libcanberra-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  libtool
BuildRequires:  glib2-devel
BuildRequires:  gtk3-devel
BuildRequires:  libX11-devel
BuildRequires:  alsa-lib
BuildRequires:  libvorbis-devel
BuildRequires:  libudev-devel

%description
libcanberra implements the XDG Sound Theme and Name Specifications for playing event sounds, with ALSA output and a GTK 3 module.

%package devel
Summary:        Development files for libcanberra
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libcanberra.

%prep
%setup -q -n libcanberra-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
./configure \
    --prefix=%{_prefix} \
    --sysconfdir=%{_sysconfdir} \
    --localstatedir=/var \
    --libdir=%{multilibdir} \
    --disable-static \
    --disable-oss \
    --disable-pulse \
    --disable-gstreamer \
    --disable-tdb \
    --disable-lynx \
    --disable-gtk \
    --disable-gtk-doc \
    --enable-alsa \
    --enable-udev \
    --enable-gtk3
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/libcanberra-all.list
test -s %{_builddir}/libcanberra-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/libcanberra-all.list > %{_builddir}/libcanberra-devel.list || :
grep -F -x -v -f %{_builddir}/libcanberra-devel.list %{_builddir}/libcanberra-all.list > %{_builddir}/libcanberra-runtime.list
test -s %{_builddir}/libcanberra-runtime.list

%files -f %{_builddir}/libcanberra-runtime.list
%license LGPL
%doc README

%files devel -f %{_builddir}/libcanberra-devel.list

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 0.30-1.m264
- Initial package for Maqui Linux 26.4
