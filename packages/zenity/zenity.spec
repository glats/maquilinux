%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 cb8f5ead7d72fb180865f41563acab99b0eca5a4a3f37df66ebfc0c5a0cbbc22

Name:           zenity
Version:        3.44.6
Release:        1.m264%{?dist}
Summary:        GTK3 dialogs for shell scripts
License:        LGPL-2.1-or-later
URL:            https://gitlab.gnome.org/GNOME/zenity
ExclusiveArch:  x86_64
Source0:        https://download.gnome.org/sources/zenity/3.44/zenity-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  meson >= 0.57.0
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  itstool
BuildRequires:  perl
BuildRequires:  glib2-devel >= 2.43.4
BuildRequires:  gtk3-devel >= 3.16.0
BuildRequires:  libnotify-devel >= 0.6.1
BuildRequires:  libX11-devel

%description
Zenity displays graphical dialogs from the command line and shell scripts.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n zenity-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
meson setup build \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --buildtype=release \
    --wrap-mode=nofallback \
    -Dlibnotify=true \
    -Dwebkitgtk=false
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build
test -x %{buildroot}%{_bindir}/zenity

%files
%license COPYING
%doc README.md NEWS
%{_bindir}/zenity
%{_bindir}/gdialog
%{_datadir}/zenity/
%{_datadir}/help/*/zenity/
%{_datadir}/locale/*/LC_MESSAGES/zenity.mo
%{_mandir}/man1/zenity.1*

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 3.44.6-1.m264
- Initial GTK3 package for Maqui Linux 26.4
