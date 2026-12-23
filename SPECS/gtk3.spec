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
Summary:        The GIMP Toolkit
License:        LGPL-2.1-or-later
URL:            https://www.gtk.org/
Source0:        https://download.gnome.org/sources/gtk+/3.24/gtk+-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  glib2-devel
BuildRequires:  gobject-introspection-devel
BuildRequires:  cairo-devel
BuildRequires:  pango-devel
BuildRequires:  gdk-pixbuf-devel
BuildRequires:  atk-devel
BuildRequires:  libX11-devel
BuildRequires:  libXext-devel
BuildRequires:  libXrender-devel
BuildRequires:  libXi-devel
BuildRequires:  libXrandr-devel
BuildRequires:  libXcursor-devel
BuildRequires:  libXfixes-devel
BuildRequires:  libXcomposite-devel
BuildRequires:  libXdamage-devel
BuildRequires:  iso-codes
BuildRequires:  harfbuzz-devel
BuildRequires:  fontconfig-devel
BuildRequires:  freetype-devel
BuildRequires:  gettext

%if "%{_target_cpu}" == "x86_64"
Provides:       libgtk-3.so.0()(64bit)
%endif

%description
GTK+ is a multi-platform toolkit for creating graphical user interfaces.

%prep
%setup -q -n gtk+-3.24.43

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
export GDK_PIXBUF_MODULEDIR="/usr/lib/i386-linux-gnu/gdk-pixbuf-2.0/2.10.0/loaders"
export GDK_PIXBUF_MODULE_FILE="/usr/lib/i386-linux-gnu/gdk-pixbuf-2.0/2.10.0/loaders.cache"
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
export GDK_PIXBUF_MODULEDIR="/usr/lib/x86_64-linux-gnu/gdk-pixbuf-2.0/2.10.0/loaders"
export GDK_PIXBUF_MODULE_FILE="/usr/lib/x86_64-linux-gnu/gdk-pixbuf-2.0/2.10.0/loaders.cache"
%endif
meson setup build \
    --prefix=/usr \
    --libdir=%{multilibdir} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Dgtk_doc=false \
    -Dintrospection=true \
    -Dman=false \
    -Dtests=false \
    -Dwayland_backend=false \
    -Ddemos=false \
    -Dexamples=false \
    -Dprint_backends=file,lpr
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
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
%{multilibdir}/libgailutil-3.so
%{multilibdir}/pkgconfig/gtk+-3.0.pc
%{multilibdir}/pkgconfig/gdk-3.0.pc
%{multilibdir}/pkgconfig/gdk-x11-3.0.pc
%{multilibdir}/pkgconfig/gtk+-unix-print-3.0.pc
%{multilibdir}/pkgconfig/gtk+-x11-3.0.pc
%{multilibdir}/pkgconfig/gail-3.0.pc
%{_datadir}/gtk-3.0/
%{_datadir}/gir-1.0/Gtk-3.0.gir
%{_datadir}/aclocal/gtk-3.0.m4
%endif

%files
%license COPYING
%doc README.md
%{multilibdir}/libgtk-3.so.*
%{multilibdir}/libgdk-3.so.*
%{multilibdir}/libgailutil-3.so.*
%{multilibdir}/girepository-1.0/Gtk-3.0.typelib
%{multilibdir}/girepository-1.0/Gdk-3.0.typelib
%{multilibdir}/girepository-1.0/GdkX11-3.0.typelib
%{_bindir}/gtk-builder-tool
%{_bindir}/gtk-encode-symbolic-svg
%{_bindir}/gtk-launch
%{_bindir}/gtk-query-immodules-3.0
%{_bindir}/gtk-query-settings
%{_bindir}/gtk-update-icon-cache
%{_datadir}/glib-2.0/schemas/org.gtk.Settings.*.xml
%{_datadir}/gettext/
%config(noreplace) %{_sysconfdir}/gtk-3.0/im-multipress.conf
%{_datadir}/gtk-3.0/
%{multilibdir}/gtk-3.0/
%{_includedir}/gail-3.0/
%{_datadir}/locale/*/LC_MESSAGES/gtk30*.mo
%{_datadir}/gir-1.0/Gdk-3.0.gir
%{_datadir}/gir-1.0/GdkX11-3.0.gir
%{_datadir}/themes/Default/gtk-3.0/gtk-keys.css
%{_datadir}/themes/Emacs/gtk-3.0/gtk-keys.css

%changelog
* Fri Dec 19 2026 Maqui Linux <info@maquilinux.org> - 3.24.43-1.m264
- Add missing files for complete GIR and immodule packaging

* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 3.24.43-1.m264
- Initial package for Maqui Linux 26.4