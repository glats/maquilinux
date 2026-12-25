%global debug_package %{nil}

Name:           polkit
Version:        128
Release:        4.m264%{?dist}
Summary:        Toolkit for defining and handling authorizations
License:        LGPL-2.0-or-later
URL:            https://gitlab.freedesktop.org/polkit/polkit
Source0:        https://gitlab.freedesktop.org/polkit/polkit/-/archive/%{version}/polkit-%{version}.tar.gz
Requires(pre):  shadow
Requires(pre):  maquilinux

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconfig
BuildRequires:  glib2-devel
BuildRequires:  dbus-devel
BuildRequires:  linux-pam-devel
BuildRequires:  duktape-devel
BuildRequires:  maquilinux-macros
Provides:       polkit-devel = %{version}-%{release}
Provides:       pkgconfig(polkit-gobject-1) = %{version}
Requires:       glib2
Requires:       dbus
Requires:       linux-pam
Requires:       duktape
Requires:       maquilinux-macros

%description
polkit (formerly PolicyKit) is a toolkit for defining and handling
authorizations. It is used for allowing unprivileged processes to speak
to privileged processes.

%prep
%autosetup -n polkit-%{version}

%build
%if "%{_target_cpu}" == "i686"
mkdir -p build32
cd build32
CC="gcc -m32" CXX="g++ -m32" \
meson setup .. \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/i386-linux-gnu \
    --libexecdir=/usr/lib/i386-linux-gnu/polkit-1 \
    --sysconfdir=/etc \
    --localstatedir=/var \
    -Dsession_tracking=elogind \
    -Dman=false \
    -Dgtk_doc=false \
    --buildtype=plain
ninja -v
cd ..
%else
mkdir -p build
cd build
meson setup .. \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/x86_64-linux-gnu \
    --libexecdir=/usr/lib/x86_64-linux-gnu/polkit-1 \
    --sysconfdir=/etc \
    --localstatedir=/var \
    -Dsession_tracking=elogind \
    -Dman=false \
    -Dgtk_doc=false \
    --buildtype=plain
ninja -v
cd ..
%endif

%install
rm -rf %{buildroot}

%if "%{_target_cpu}" == "i686"
cd build32
DESTDIR=%{buildroot} ninja install
cd ..
%else
cd build
DESTDIR=%{buildroot} ninja install
cd ..
%endif

# Remove static libraries
find %{buildroot} -name '*.a' -delete

# Create required directories
install -d -m 0755 %{buildroot}/etc/polkit-1/rules.d
install -d -m 0755 %{buildroot}/etc/polkit-1/localauthority.conf.d
install -d -m 0755 %{buildroot}/usr/share/polkit-1/rules.d

# Default rules
cat > %{buildroot}/etc/polkit-1/rules.d/50-default.rules << 'EOF'
polkit.addAdminRule(function(action, subject) {
    return ["unix-group:wheel"];
});
EOF

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | awk '
    $0 ~ "^/etc/polkit-1/"   { print "%%config(noreplace) " $0; next }
                             { print }
' > %{_builddir}/polkit-files.list

%pre
getent group polkitd >/dev/null || groupadd -r polkitd
getent passwd polkitd >/dev/null || useradd -r -g polkitd -d / -s /usr/sbin/nologin polkitd

%files -f %{_builddir}/polkit-files.list
%defattr(-,root,root,-)
%dir %attr(0750,root,polkitd) /etc/polkit-1/rules.d
%dir %attr(0755,root,root) /etc/polkit-1/localauthority.conf.d
%dir %attr(0755,root,root) /usr/share/polkit-1/rules.d

%changelog
* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - %{version}-4.m264
- Install the accounts database package before the %pre scriptlet adds the service account; installing it later replaced the account

* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - %{version}-3.m264
- Require shadow before the user and group creating %pre scriptlet runs

* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 128-2.m264
- Drop -Djs_engine: polkit 128 no longer offers a choice of JS engine.

* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 128-2.m264
- Provide polkit-devel and pkgconfig(polkit-gobject-1); headers and pkg-config files ship in this package.

* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 128-1.m264
- Initial Maqui Linux release with m264 tag
- Meson options -Djs_engine=duktape -Dsession_tracking=elogind
- Depends on duktape