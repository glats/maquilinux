%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 6ca6205e6f89502c76bd73c2355a8ef9e3f60e478895820b94be6dde739cc798

Name:           mate-control-center
Version:        1.28.2
Release:        2.m264%{?dist}
Summary:        MATE control center
License:        GPL-2.0-or-later
URL:            https://mate-desktop.org/
ExclusiveArch:  x86_64
Source0:        https://github.com/mate-desktop/mate-control-center/releases/download/v%{version}/mate-control-center-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  gettext
BuildRequires:  itstool
BuildRequires:  yelp-tools
BuildRequires:  glib2-devel >= 2.64.0
BuildRequires:  gtk3-devel >= 3.22.0
BuildRequires:  pango-devel
BuildRequires:  libxml2-devel
BuildRequires:  dconf-devel >= 0.13.4
BuildRequires:  fontconfig-devel
BuildRequires:  libgtop-devel
BuildRequires:  udisks2-devel
BuildRequires:  polkit-devel
BuildRequires:  libmatekbd-devel
BuildRequires:  libxklavier-devel >= 5.2
BuildRequires:  libX11-devel >= 1.8
BuildRequires:  libXi-devel >= 1.5
BuildRequires:  libXext-devel
BuildRequires:  libXcursor-devel
BuildRequires:  libXScrnSaver-devel
BuildRequires:  libcanberra-devel
BuildRequires:  mate-desktop-devel >= 1.27.1
BuildRequires:  marco-devel
BuildRequires:  mate-menus-devel >= 1.21.0
BuildRequires:  libmateweather-devel
Requires:       dconf
Requires:       polkit
Requires:       udisks2
Requires:       libmatekbd
Requires:       mate-menus

%description
mate-control-center is the MATE settings application, providing the
appearance, keyboard, display, power and user administration capplets.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n mate-control-center-%{version}

# The libappindicator option is a free-form string whose fallback branch sets
# ayatana = true, so no value disables AppIndicator support. Restore that.
sed -i '/^else$/,/^endif$/ s/^  ayatana = true$/  ayatana = false/' meson.build

# typing-break is the only consumer of AppIndicator and includes one of those
# headers unconditionally, so skip that subdirectory when neither library is
# present instead of failing the whole build.
python3 - <<'PYEOF'
import re
p='meson.build'
s=open(p).read()
s=s.replace("subdir('typing-break')",
            "if appindicator or ayatana\n  subdir('typing-break')\nendif")
open(p,'w').write(s)
PYEOF

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
meson setup build --prefix=%{_prefix} --libdir=%{multilibdir} --buildtype=release --wrap-mode=nofallback -Daccountsservice=disabled -Dlibappindicator=no
ninja -C build %{?_smp_mflags}

%install
DESTDIR=%{buildroot} ninja -C build install
rm -f %{buildroot}%{multilibdir}/*.la

%post
glib-compile-schemas %{_datadir}/glib-2.0/schemas >/dev/null 2>&1 || :

%postun
glib-compile-schemas %{_datadir}/glib-2.0/schemas >/dev/null 2>&1 || :

%files
%license COPYING
%doc README NEWS
%{_bindir}/mate-*
%{_datadir}/applications/mate-*.desktop
%{_datadir}/desktop-directories/
%{_sysconfdir}/xdg/menus/matecc.menu
%{_datadir}/mate-control-center/
%{_datadir}/glib-2.0/schemas/org.mate.*.gschema.xml
%{_datadir}/help/*/mate-control-center/
%{_datadir}/applications/matecc.desktop
%{_sbindir}/mate-display-properties-install-systemwide
%{multilibdir}/pkgconfig/mate-*.pc
%{_mandir}/man1/mate-*.1*
%{_datadir}/locale/*/LC_MESSAGES/mate-control-center.mo
%{_datadir}/icons/hicolor/*/*/*
%{_datadir}/mate-time-admin/
%{_datadir}/thumbnailers/
%{_datadir}/mime/packages/mate-theme-package.xml
%{_datadir}/polkit-1/actions/org.mate.*.policy

%changelog
* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 1.28.2-2.m264
- Pass -Dlibappindicator=no: the option is a string and any other value
  selects the Ayatana AppIndicator branch, which is not packaged.

* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.28.2-1.m264
- Initial package for Maqui Linux 26.4
