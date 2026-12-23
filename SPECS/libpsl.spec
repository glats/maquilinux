%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu

Name:           libpsl
Version:        0.23.3
Release:        1.m264%{?dist}
Summary:        Public Suffix List library
License:        MIT
URL:            https://rockdaboot.github.io/libpsl/
ExclusiveArch:  x86_64
Source0:        https://github.com/rockdaboot/libpsl/releases/download/%{version}/libpsl-%{version}.tar.gz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  python3

%description
libpsl provides functions to look up domain names against the Public Suffix List, built with the bundled list data.

%package devel
Summary:        Development files for libpsl
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libpsl.

%prep
%setup -q -n libpsl-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
meson setup build \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --sysconfdir=%{_sysconfdir} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Druntime=no \
    -Dbuiltin=true \
    -Dtests=false \
    -Ddocs=false
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
rm -f %{buildroot}%{multilibdir}/*.la
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/libpsl-all.list
test -s %{_builddir}/libpsl-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/libpsl-all.list > %{_builddir}/libpsl-devel.list || :
grep -F -x -v -f %{_builddir}/libpsl-devel.list %{_builddir}/libpsl-all.list > %{_builddir}/libpsl-runtime.list
test -s %{_builddir}/libpsl-runtime.list

%files -f %{_builddir}/libpsl-runtime.list
%license COPYING
%doc AUTHORS NEWS README.md

%files devel -f %{_builddir}/libpsl-devel.list

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 0.23.3-1.m264
- Initial package for Maqui Linux 26.4
