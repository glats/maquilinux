%global debug_package %{nil}

Name:           wireplumber
Version:        0.5.21
Release:        1.m264%{?dist}
Summary:        Session / policy manager implementation for PipeWire
License:        MIT
URL:            https://pipewire.org/
Source0:        https://gitlab.freedesktop.org/pipewire/wireplumber/-/archive/%{version}/wireplumber-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconfig
BuildRequires:  glib2-devel
BuildRequires:  pipewire
BuildRequires:  lua
BuildRequires:  maquilinux-macros
Requires:       glib2
Requires:       pipewire
Requires:       maquilinux-macros

%description
WirePlumber is a modular session / policy manager implementation for
PipeWire. It manages the PipeWire graph, devices, nodes, and links.

%prep
%autosetup -n wireplumber-%{version}

%build
%if "%{_target_cpu}" == "i686"
mkdir -p build32
cd build32
CC="gcc -m32" CXX="g++ -m32" \
meson setup .. \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/i386-linux-gnu \
    --libexecdir=/usr/lib/i386-linux-gnu/wireplumber \
    --sysconfdir=/etc \
    --localstatedir=/var \
    -Dsystemd=disabled \
    -Ddoc=disabled \
    -Dintrospection=disabled \
    -Delogind=disabled \
    -Dsystemd-user-service=false \
    -Dsystem-lua=true \
    --buildtype=plain
ninja -v
cd ..
%else
mkdir -p build
cd build
meson setup .. \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/x86_64-linux-gnu \
    --libexecdir=/usr/lib/x86_64-linux-gnu/wireplumber \
    --sysconfdir=/etc \
    --localstatedir=/var \
    -Dsystemd=disabled \
    -Ddoc=disabled \
    -Dintrospection=disabled \
    -Delogind=disabled \
    -Dsystemd-user-service=false \
    -Dsystem-lua=true \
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

# Remove systemd units
rm -rf %{buildroot}/usr/lib/systemd

# Default configuration
install -d -m 0755 %{buildroot}/etc/wireplumber
cat > %{buildroot}/etc/wireplumber/wireplumber.conf << 'EOF'
wireplumber.components = [
    { name = wireplumber-module-core }
    { name = wireplumber-module-device }
    { name = wireplumber-module-node }
    { name = wireplumber-module-portal }
    { name = wireplumber-module-access }
    { name = wireplumber-module-lua-scripting }
    { name = wireplumber-module-mixer }
    { name = wireplumber-module-monitor }
    { name = wireplumber-module-reserve-device }
    { name = wireplumber-module-session }
]
EOF

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | awk '
    $0 ~ "^/etc/wireplumber/" { print "%%config(noreplace) " $0; next }
                              { print }
' > %{_builddir}/wireplumber-files.list

%files -f %{_builddir}/wireplumber-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 0.5.21-1.m264
- Initial Maqui Linux release with m264 tag
- Built without systemd, docs, man, lua