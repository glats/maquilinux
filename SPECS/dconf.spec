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

Name:           dconf
Version:        0.40.0
Release:        1.m264%{?dist}
Summary:        Configuration database system
License:        LGPL-2.1-or-later
URL:            https://gitlab.gnome.org/GNOME/dconf
Source0:        https://download.gnome.org/sources/dconf/0.40/dconf-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  glib2-devel
BuildRequires:  dbus-devel
BuildRequires:  vala-devel
BuildRequires:  bash-completion

%description
dconf is a low-level configuration system. Its main purpose is to provide a
backend to GSettings on platforms that don't already have configuration
storage systems.

%prep
%setup -q -n dconf-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson --sysconfdir=%{_sysconfdir} --libexecdir=%{_libexecdir} -Dman=false -Dvapi=false -Dbash_completion=false
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson --sysconfdir=%{_sysconfdir} --libexecdir=%{_libexecdir} -Dman=false
%endif
%meson_build

%install
%meson_install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
rm -f %{buildroot}%{multilibdir}/libdconf.so
rm -f %{buildroot}%{_libexecdir}/dconf-service
rm -f %{buildroot}%{_datadir}/dbus-1/services/ca.desrt.dconf.service
rm -f %{buildroot}%{_prefix}/lib/systemd/user/dconf.service
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for dconf
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against dconf.

%files devel
%license COPYING
%{_includedir}/dconf/
%{multilibdir}/libdconf.so
%{multilibdir}/pkgconfig/dconf.pc
%{_datadir}/vala/vapi/dconf.deps
%{_datadir}/vala/vapi/dconf.vapi
%endif

%files
%license COPYING
%doc NEWS README
%{multilibdir}/libdconf.so.*
%{multilibdir}/gio/modules/libdconfsettings.so
%if "%{_target_cpu}" == "x86_64"
%{_bindir}/dconf
%{_libexecdir}/dconf-service
%{_datadir}/dbus-1/services/ca.desrt.dconf.service
%{_prefix}/lib/systemd/user/dconf.service
%{_datadir}/bash-completion/completions/dconf
%endif

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 0.40.0-1.m264
- Initial package for Maqui Linux 26.4