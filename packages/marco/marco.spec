%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 2496e5e40ee980cd6849493ac3e0f8fd0dec8b81c674da8d9ba19a577f0ac2e1

Name:           marco
Version:        1.28.1
Release:        1.m264%{?dist}
Summary:        MATE window manager
License:        GPL-2.0-or-later
URL:            https://mate-desktop.org/
ExclusiveArch:  x86_64
Source0:        https://github.com/mate-desktop/marco/releases/download/v%{version}/marco-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  gdk-pixbuf
BuildRequires:  itstool
BuildRequires:  libxml2
BuildRequires:  zenity
BuildRequires:  glib2-devel >= 2.58.0
BuildRequires:  gtk3-devel >= 3.22.0
BuildRequires:  pango-devel
BuildRequires:  libcanberra-devel
BuildRequires:  libgtop-devel
BuildRequires:  mate-desktop-devel >= 1.27.1
BuildRequires:  libICE-devel
BuildRequires:  libSM-devel
BuildRequires:  libX11-devel
BuildRequires:  libXcomposite-devel
BuildRequires:  libXcursor-devel
BuildRequires:  libXdamage-devel
BuildRequires:  libXext-devel
BuildRequires:  libXfixes-devel
BuildRequires:  libXinerama-devel
BuildRequires:  libXrandr-devel
BuildRequires:  libXrender-devel
BuildRequires:  libXres-devel
BuildRequires:  startup-notification-devel
Requires:       zenity

%description
Marco is the MATE window manager. It is a lightweight GTK+ window manager
using traditional desktop metaphors.

%package devel
Summary:        Development files for Marco
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and linker files for developing against Marco internals.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n marco-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
%configure --libdir=%{multilibdir} --disable-static \
    --enable-sm --enable-startup-notification --enable-compositor \
    --enable-xinerama --enable-shape --enable-xsync
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/libmarco-private.la

%files
%license COPYING
%doc README NEWS
%{_bindir}/marco
%{_bindir}/marco-message
%{_bindir}/marco-theme-viewer
%{_bindir}/marco-window-demo
%{multilibdir}/libmarco-private.so.2*
%{_datadir}/applications/marco.desktop
%{_datadir}/glib-2.0/schemas/org.mate.marco.gschema.xml
%{_datadir}/help/C/creating-marco-themes/
%{_datadir}/locale/*/LC_MESSAGES/marco.mo
%{_datadir}/marco/
%{_datadir}/mate-control-center/keybindings/50-marco-*.xml
%{_datadir}/mate/wm-properties/marco-wm.desktop
%{_datadir}/themes/*/metacity-1/
%{_mandir}/man1/marco*.1*

%files devel
%{_includedir}/marco-1/
%{multilibdir}/libmarco-private.so
%{multilibdir}/pkgconfig/libmarco-private.pc

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.28.1-1.m264
- Build the verified release tarball with Autotools and package its runtime and development files

* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 1.28.1-1.m264
- Initial package for Maqui Linux 26.4