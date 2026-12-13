%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%if "%{_target_cpu}" == "i686"
%global multilibdir /usr/lib/i386-linux-gnu
%global enable_devel 0
%else
%global multilibdir /usr/lib/x86_64-linux-gnu
%global enable_devel 1
%endif

Name:           gtk3
Version:        3.24.43
Release:        1.m264%{?dist}
Summary:        GTK+ 3 multi-platform toolkit
License:        LGPL-2.1-or-later
URL:            https://www.gtk.org/
Source0:        https://download.gnome.org/sources/gtk/3.24/gtk-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  glib2-devel
BuildRequires:  cairo-devel
BuildRequires:  pango-devel
BuildRequires:  gdk-pixbuf-devel
BuildRequires:  atk-devel
BuildRequires:  libepoxy-devel
BuildRequires:  libxkbcommon-devel
BuildRequires:  wayland-devel
BuildRequires:  wayland-protocols
BuildRequires:  libX11-devel
BuildRequires:  libXext-devel
BuildRequires:  libXfixes-devel
BuildRequires:  libXdamage-devel
BuildRequires:  libXi-devel
BuildRequires:  libXrandr-devel
BuildRequires:  libXcursor-devel
BuildRequires:  libXcomposite-devel
BuildRequires:  libXinerama-devel
BuildRequires:  libxshmfence-devel
BuildRequires:  libudev-devel
BuildRequires:  shared-mime-info
BuildRequires:  desktop-file-utils
BuildRequires:  hicolor-icon-theme
BuildRequires:  adwaita-icon-theme
BuildRequires:  gobject-introspection-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libgtk-3.so.0()(64bit)
Provides:       libgdk-3.so.0()(64bit)
Provides:       libgdk_pixbuf-2.0.so.0()(64bit)
%endif

%description
GTK+ is a multi-platform toolkit for creating graphical user interfaces.

%prep
%setup -q -n gtk-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson \
    -Dx11-backend=true \
    -Dwayland-backend=true \
    -Dbroadway-backend=true \
    -Dprint-backends=file,lpr \
    -Dmedia-gstreamer=disabled \
    -Dintrospection=enabled \
    -Ddemos=false \
    -Dtests=false \
    -Dman=false \
    -Dgtk_doc=false \
    -Dcloudproviders=disabled \
    -Dcolord=disabled
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson \
    -Dx11-backend=true \
    -Dwayland-backend=true \
    -Dbroadway-backend=true \
    -Dprint-backends=file,lpr \
    -Dmedia-gstreamer=disabled \
    -Dintrospection=enabled \
    -Ddemos=false \
    -Dtests=false \
    -Dman=false \
    -Dgtk_doc=false \
    -Dcloudproviders=disabled \
    -Dcolord=disabled
%endif
%meson_build

%install
%meson_install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
rm -rf %{buildroot}%{_libdir}/gtk-3.0
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for gtk3
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against gtk3.

%files devel
%license COPYING
%{_includedir}/gtk-3.0/
%{multilibdir}/libgtk-3.so
%{multilibdir}/libgdk-3.so
%{multilibdir}/pkgconfig/gtk+-3.0.pc
%{multilibdir}/pkgconfig/gdk-3.0.pc
%{multilibdir}/pkgconfig/gdk-x11-3.0.pc
%{multilibdir}/pkgconfig/gdk-wayland-3.0.pc
%{multilibdir}/pkgconfig/gdk-broadway-3.0.pc
%{_datadir}/gtk-3.0/
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libgtk-3.so.0*
%{multilibdir}/libgdk-3.so.0*
%{_libdir}/gtk-3.0/
%{_bindir}/gtk-*
%{_datadir}/gtk-3.0/
%{_datadir}/themes/
%{_datadir}/icons/

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 3.24.43-1.m264
- Initial package for Maqui Linux 26.4