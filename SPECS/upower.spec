%global source0_sha256 7fcd51bece2526dbee5170feb3ffd1adab5b0cd023575f1fd119d969b73f4b90

%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir %{_prefix}/lib/%{_target_cpu}-linux-gnu

Name:           upower
Version:        1.90.10
Release:        1.m264%{?dist}
Summary:        Power management service
License:        GPL-2.0-or-later
URL:            https://upower.freedesktop.org/
ExclusiveArch:  x86_64
Source0:        https://gitlab.freedesktop.org/upower/upower/-/archive/v%{version}/upower-v%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel
BuildRequires:  libgudev-devel
BuildRequires:  libudev-devel
BuildRequires:  polkit-devel

Requires:       dbus
Requires:       polkit
Requires:       udev

%description
UPower provides the org.freedesktop.UPower D-Bus service that enumerates power
sources and reports battery and AC adapter state to desktop environments.

%package devel
Summary:        Development files for UPower
Requires:       %{name}%{?_isa} = %{version}-%{release}
Provides:       pkgconfig(upower-glib) = %{version}

%description devel
Headers and pkg-config metadata for developing against libupower-glib.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n upower-v%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
meson setup build \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --libexecdir=%{_prefix}/libexec \
    --sysconfdir=%{_sysconfdir} \
    --localstatedir=/var \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Dman=false \
    -Dgtk-doc=false \
    -Dintrospection=disabled \
    -Didevice=disabled \
    -Dpolkit=enabled \
    -Dos_backend=linux \
    -Dsystemdsystemunitdir=no \
    -Dudevrulesdir=%{_prefix}/lib/udev/rules.d \
    -Dudevhwdbdir=%{_prefix}/lib/udev/hwdb.d \
    -Dzshcompletiondir=no
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
rm -f %{buildroot}%{multilibdir}/*.la
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/upower-all.list
test -s %{_builddir}/upower-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/)' %{_builddir}/upower-all.list > %{_builddir}/upower-devel.list || :
grep -F -x -v -f %{_builddir}/upower-devel.list %{_builddir}/upower-all.list > %{_builddir}/upower-runtime.list
test -s %{_builddir}/upower-runtime.list
test -s %{_builddir}/upower-devel.list

%files -f %{_builddir}/upower-runtime.list
%license COPYING
%doc NEWS README.md

%files devel -f %{_builddir}/upower-devel.list

%post -p %{_sbindir}/ldconfig

%postun -p %{_sbindir}/ldconfig

%changelog
* Tue Dec 22 2026 Maqui Linux <info@maquilinux.org> - 1.90.10-1.m264
- Initial package for Maqui Linux 26.4
