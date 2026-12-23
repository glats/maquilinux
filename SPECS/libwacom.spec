%global source0_sha256 40462434a8568e3c0a75c18a5452aa50e041819363853090c4e7ba7e23a4a180

%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir %{_prefix}/lib/%{_target_cpu}-linux-gnu

Name:           libwacom
Version:        2.12.0
Release:        1.m264%{?dist}
Summary:        Tablet information client library
License:        MIT
URL:            https://github.com/linuxwacom/libwacom
ExclusiveArch:  x86_64
Source0:        https://github.com/linuxwacom/libwacom/releases/download/libwacom-%{version}/libwacom-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  python3
BuildRequires:  glib2-devel
BuildRequires:  libgudev-devel
BuildRequires:  libevdev-devel

Requires:       udev

%description
libwacom provides a database of Wacom and other graphics tablet devices and
the functions to query it, used by libinput and the desktop settings tools.

%package devel
Summary:        Development files for libwacom
Requires:       %{name}%{?_isa} = %{version}-%{release}
Provides:       pkgconfig(libwacom) = %{version}

%description devel
Headers and pkg-config metadata for developing against libwacom.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n libwacom-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
meson setup build \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --sysconfdir=%{_sysconfdir} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Dtests=disabled \
    -Ddocumentation=disabled \
    -Dudev-dir=%{_prefix}/lib/udev
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
rm -f %{buildroot}%{multilibdir}/*.la
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/libwacom-all.list
test -s %{_builddir}/libwacom-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/)' %{_builddir}/libwacom-all.list > %{_builddir}/libwacom-devel.list || :
grep -F -x -v -f %{_builddir}/libwacom-devel.list %{_builddir}/libwacom-all.list > %{_builddir}/libwacom-runtime.list
test -s %{_builddir}/libwacom-runtime.list
test -s %{_builddir}/libwacom-devel.list

%files -f %{_builddir}/libwacom-runtime.list
%license COPYING
%doc README.md NEWS

%files devel -f %{_builddir}/libwacom-devel.list

%post -p %{_sbindir}/ldconfig

%postun -p %{_sbindir}/ldconfig

%changelog
* Tue Dec 22 2026 Maqui Linux <info@maquilinux.org> - 2.12.0-1.m264
- Initial package for Maqui Linux 26.4
