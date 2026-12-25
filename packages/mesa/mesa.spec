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

Name:           mesa
Version:        25.0.7
Release:        1.m264%{?dist}
Summary:        OpenGL implementation
License:        MIT
URL:            https://www.mesa3d.org/
Source0:        https://archive.mesa3d.org/mesa-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  libdrm-devel
BuildRequires:  expat-devel
BuildRequires:  libxcb-devel
BuildRequires:  libX11-devel
BuildRequires:  libXext-devel
BuildRequires:  libXfixes-devel
BuildRequires:  libXdamage-devel
BuildRequires:  libXshmfence-devel
BuildRequires:  libXxf86vm-devel
BuildRequires:  libXrandr-devel
BuildRequires:  libXrender-devel
BuildRequires:  libXi-devel
BuildRequires:  wayland-devel
BuildRequires:  wayland-protocols
BuildRequires:  zlib-devel
BuildRequires:  zstd-devel
BuildRequires:  libxml2-devel
BuildRequires:  python3-mako
BuildRequires:  python3-pyyaml

%if "%{_target_cpu}" == "x86_64"
Provides:       libgbm.so.1()(64bit)
Provides:       libglapi.so.0()(64bit)
Provides:       libEGL_mesa.so.0()(64bit)
Provides:       libGLX_mesa.so.0()(64bit)
Provides:       mesa-dri-drivers
%endif

%description
Mesa is an open-source implementation of the OpenGL specification.

%prep
%setup -q -n mesa-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson \
    -Dplatforms=x11,wayland \
    -Dgallium-drivers=softpipe \
    -Dvulkan-drivers= \
    -Degl=enabled \
    -Dgbm=enabled \
    -Dglx=dri \
    -Dgles1=enabled \
    -Dgles2=enabled \
    -Dopengl=true \
    -Dllvm=disabled \
    -Dvalgrind=disabled \
    -Dzstd=enabled \
    -Dgallium-va=disabled \
    -Dgallium-vdpau=disabled \
    -Dgallium-xa=disabled \
    -Dgallium-opencl=disabled \
    -Dstrip=true
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson \
    -Dplatforms=x11,wayland \
    -Dgallium-drivers=softpipe \
    -Dvulkan-drivers= \
    -Degl=enabled \
    -Dgbm=enabled \
    -Dglx=dri \
    -Dgles1=enabled \
    -Dgles2=enabled \
    -Dopengl=true \
    -Dllvm=disabled \
    -Dvalgrind=disabled \
    -Dzstd=enabled \
    -Dgallium-va=disabled \
    -Dgallium-vdpau=disabled \
    -Dgallium-xa=disabled \
    -Dgallium-opencl=disabled \
    -Dstrip=true
%endif
%meson_build

%install
%meson_install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
rm -rf %{buildroot}%{_datadir}/dri
rm -rf %{buildroot}%{_datadir}/vulkan/icd.d
%endif

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/mesa-all.list
find . -type l -printf '/%%P\n' | LC_ALL=C sort | grep -E '^%{multilibdir}/lib[^/]*\.so$' > %{_builddir}/mesa-sym.list || :
grep -E '^/usr/include/|/pkgconfig/' %{_builddir}/mesa-all.list | cat - %{_builddir}/mesa-sym.list | LC_ALL=C sort -u > %{_builddir}/mesa-devel.list
grep -vxFf %{_builddir}/mesa-devel.list %{_builddir}/mesa-all.list > %{_builddir}/mesa-main.list || :

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for mesa
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against mesa.

%files devel -f %{_builddir}/mesa-devel.list
%license docs/license.rst
%endif

%files -f %{_builddir}/mesa-main.list
%license docs/license.rst

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 26.3.0-1.m264
- Initial package for Maqui Linux 26.4
- Gallium drivers: softpipe (LLVM disabled)
- Vulkan drivers: intel, amd