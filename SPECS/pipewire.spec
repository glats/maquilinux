%global debug_package %{nil}

Name:           pipewire
Version:        1.6.12
Release:        1.m264%{?dist}
Summary:        Audio and video processing engine multimedia server
License:        MIT
URL:            https://pipewire.org/
Source0:        https://gitlab.freedesktop.org/pipewire/pipewire/-/archive/%{version}/pipewire-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconfig
BuildRequires:  glib2-devel
BuildRequires:  alsa-lib
BuildRequires:  libudev-devel
BuildRequires:  dbus-devel
BuildRequires:  maquilinux-macros
Requires:       glib2
Requires:       alsa-lib
Requires:       udev
Requires:       dbus
Requires:       maquilinux-macros

%description
PipeWire is a server and user space API to deal with multimedia pipelines.
It provides low-latency, graph-based processing of audio and video streams.

%prep
%autosetup -n pipewire-%{version}

%build
%if "%{_target_cpu}" == "i686"
mkdir -p build32
cd build32
CC="gcc -m32" CXX="g++ -m32" \
meson setup .. \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/i386-linux-gnu \
    --libexecdir=/usr/lib/i386-linux-gnu/pipewire-0.3 \
    --sysconfdir=/etc \
    --localstatedir=/var \
    -Dlibsystemd=disabled \
    -Dsystemd-system-service=disabled \
    -Dsystemd-user-service=disabled \
    -Dlogind=disabled \
    -Dudevrulesdir=/usr/lib/udev/rules.d \
    -Dsession-managers=[] \
    -Ddocs=disabled \
    -Dman=disabled \
    -Dgstreamer=disabled \
    -Dbluez5=disabled \
    -Dv4l2=disabled \
    --buildtype=plain
ninja -v
cd ..
%else
mkdir -p build
cd build
meson setup .. \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/x86_64-linux-gnu \
    --libexecdir=/usr/lib/x86_64-linux-gnu/pipewire-0.3 \
    --sysconfdir=/etc \
    --localstatedir=/var \
    -Dlibsystemd=disabled \
    -Dsystemd-system-service=disabled \
    -Dsystemd-user-service=disabled \
    -Dlogind=disabled \
    -Dudevrulesdir=/usr/lib/udev/rules.d \
    -Dsession-managers=[] \
    -Ddocs=disabled \
    -Dman=disabled \
    -Dgstreamer=disabled \
    -Dbluez5=disabled \
    -Dv4l2=disabled \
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

# Default configuration for ALSA
install -d -m 0755 %{buildroot}/etc/pipewire/pipewire.conf.d
cat > %{buildroot}/etc/pipewire/pipewire.conf.d/99-alsa.conf << 'EOF'
context.modules = [
    { name = libpipewire-module-alsa-sequencer }
    { name = libpipewire-module-metadata }
    { name = libpipewire-module-spa-device-factory }
    { name = libpipewire-module-spa-node-factory }
    { name = libpipewire-module-client-node }
    { name = libpipewire-module-client-device }
    { name = libpipewire-module-protocol-native }
    { name = libpipewire-module-profiler }
    { name = libpipewire-module-rtkit }
    { name = libpipewire-module-session-manager }
]
EOF

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | awk '
    $0 ~ "^/etc/pipewire/" { print "%%config(noreplace) " $0; next }
                           { print }
' > %{_builddir}/pipewire-files.list

%files -f %{_builddir}/pipewire-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.6.12-1.m264
- Initial Maqui Linux release with m264 tag
- Built without systemd, session managers, gstreamer, bluez5, v4l2