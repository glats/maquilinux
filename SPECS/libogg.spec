%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu

Name:           libogg
Version:        1.3.6
Release:        1.m264%{?dist}
Summary:        Ogg bitstream library
License:        BSD-3-Clause
URL:            https://xiph.org/ogg/
ExclusiveArch:  x86_64
Source0:        https://downloads.xiph.org/releases/ogg/libogg-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf

%description
libogg is the reference library for the Ogg multimedia container format.

%package devel
Summary:        Development files for libogg
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libogg.

%prep
%setup -q -n libogg-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
./configure \
    --prefix=%{_prefix} \
    --sysconfdir=%{_sysconfdir} \
    --localstatedir=/var \
    --libdir=%{multilibdir} \
    --disable-static
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/libogg-all.list
test -s %{_builddir}/libogg-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/libogg-all.list > %{_builddir}/libogg-devel.list || :
grep -F -x -v -f %{_builddir}/libogg-devel.list %{_builddir}/libogg-all.list > %{_builddir}/libogg-runtime.list
test -s %{_builddir}/libogg-runtime.list

%files -f %{_builddir}/libogg-runtime.list
%license COPYING
%doc AUTHORS README.md

%files devel -f %{_builddir}/libogg-devel.list

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.3.6-1.m264
- Initial package for Maqui Linux 26.4
