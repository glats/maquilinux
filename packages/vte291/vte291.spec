%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu

Name:           vte291
Version:        0.78.7
Release:        1.m264%{?dist}
Summary:        Terminal emulator widget for GTK 3
License:        LGPL-3.0-or-later
URL:            https://gitlab.gnome.org/GNOME/vte
ExclusiveArch:  x86_64
Source0:        https://download.gnome.org/sources/vte/0.78/vte-%{version}.tar.xz

BuildRequires:  gcc-c++
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  glib2-devel
BuildRequires:  gtk3-devel
BuildRequires:  cairo-devel
BuildRequires:  pango-devel
BuildRequires:  fribidi-devel
BuildRequires:  pcre2
BuildRequires:  lz4-devel

%description
VTE is a terminal emulator widget library for GTK 3.

%package devel
Summary:        Development files for vte291
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against vte291.

%prep
%setup -q -n vte-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
meson setup build \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --sysconfdir=%{_sysconfdir} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Dgtk3=true \
    -Dgtk4=false \
    -Dgir=false \
    -Dvapi=false \
    -Dglade=false \
    -Ddocs=false \
    -Dgnutls=false \
    -Dicu=false \
    -D_systemd=false \
    -Dfribidi=true \
    -Da11y=true
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
rm -f %{buildroot}%{multilibdir}/*.la
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/vte291-all.list
test -s %{_builddir}/vte291-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$|%{multilibdir}/pkgconfig/|/usr/lib/pkgconfig/|/usr/share/pkgconfig/|/usr/share/gir-1.0/|/usr/share/vala/|/usr/share/aclocal/)' %{_builddir}/vte291-all.list > %{_builddir}/vte291-devel.list || :
grep -F -x -v -f %{_builddir}/vte291-devel.list %{_builddir}/vte291-all.list > %{_builddir}/vte291-runtime.list
test -s %{_builddir}/vte291-runtime.list

%files -f %{_builddir}/vte291-runtime.list
%license COPYING.LGPL3 COPYING.XTERM COPYING.GPL3
%doc AUTHORS README.md

%files devel -f %{_builddir}/vte291-devel.list

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 0.78.7-1.m264
- Initial package for Maqui Linux 26.4
