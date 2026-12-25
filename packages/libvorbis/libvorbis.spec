%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu

Name:           libvorbis
Version:        1.3.7
Release:        1.m264%{?dist}
Summary:        Vorbis audio codec library
License:        BSD-3-Clause
URL:            https://xiph.org/vorbis/
ExclusiveArch:  x86_64
Source0:        https://downloads.xiph.org/releases/vorbis/libvorbis-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  libogg-devel

%description
libvorbis is the reference implementation of the Vorbis audio codec.

%package devel
Summary:        Development files for libvorbis
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libvorbis.

%prep
%setup -q -n libvorbis-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
./configure \
    --prefix=%{_prefix} \
    --sysconfdir=%{_sysconfdir} \
    --localstatedir=/var \
    --libdir=%{multilibdir} \
    --disable-static \
    --disable-examples \
    --disable-docs
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/libvorbis-all.list
test -s %{_builddir}/libvorbis-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/libvorbis-all.list > %{_builddir}/libvorbis-devel.list || :
grep -F -x -v -f %{_builddir}/libvorbis-devel.list %{_builddir}/libvorbis-all.list > %{_builddir}/libvorbis-runtime.list
test -s %{_builddir}/libvorbis-runtime.list

%files -f %{_builddir}/libvorbis-runtime.list
%license COPYING
%doc AUTHORS

%files devel -f %{_builddir}/libvorbis-devel.list

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.3.7-1.m264
- Initial package for Maqui Linux 26.4
