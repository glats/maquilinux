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
Version:        26.3.0
Release:        1.m264%{?dist}
Summary:        OpenGL implementation
License:        MIT
URL:            https://www.mesa3d.org/
Source0:        https://mesa.freedesktop.org/archive/mesa-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  libdrm-devel
BuildRequires:  libexpat-devel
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
BuildRequires:  libvulkan-devel
BuildRequires:  spirv-tools-devel
BuildRequires:  glslang-devel
BuildRequires:  libunwind-devel
BuildRequires:  valgrind-devel
BuildRequires:  zlib-devel
BuildRequires:  zstd-devel
BuildRequires:  libxml2-devel
BuildRequires:  python3-mako
BuildRequires:  python3-ply
BuildRequires:  llvm-devel
BuildRequires:  clang-devel
BuildRequires:  libclc-devel
BuildRequires:  libva-devel
BuildRequires:  libvdpau-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libGL.so.1()(64bit)
Provides:       libEGL.so.1()(64bit)
Provides:       libGLESv1_CM.so.1()(64bit)
Provides:       libGLESv2.so.2()(64bit)
Provides:       libgbm.so.1()(64bit)
Provides:       libxatracker.so.2()(64bit)
Provides:       libOSMesa.so.8()(64bit)
Provides:       libglapi.so.0()(64bit)
Provides:       mesa-dri-drivers
Provides:       mesa-vulkan-drivers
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
    -Ddri-drivers= \
    -Dgallium-drivers=iris,radeonsi,nouveau,virgl,llvmpipe,zink \
    -Dvulkan-drivers=intel,amd \
    -Degl=enabled \
    -Dgbm=enabled \
    -Dglx=dri \
    -Dgles1=enabled \
    -Dgles2=enabled \
    -Dopengl=true \
    -Dllvm=enabled \
    -Dshared-llvm=enabled \
    -Dvalgrind=enabled \
    -Dvideo-codecs=vc1dec,h264dec,h264enc,h265dec,h265enc \
    -Dtools=drm-shim,etnaviv,freedreno,panfrost \
    -Dzstd=enabled \
    -Dgallium-vdpau=enabled \
    -Dgallium-va=enabled \
    -Dgallium-xa=enabled \
    -Dgallium-xvmc=disabled \
    -Dgallium-omx=disabled \
    -Dgallium-opencl=disabled \
    -Dbuildtype=release \
    -Dstrip=true
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson \
    -Dplatforms=x11,wayland \
    -Ddri-drivers= \
    -Dgallium-drivers=iris,radeonsi,nouveau,virgl,llvmpipe,zink \
    -Dvulkan-drivers=intel,amd \
    -Degl=enabled \
    -Dgbm=enabled \
    -Dglx=dri \
    -Dgles1=enabled \
    -Dgles2=enabled \
    -Dopengl=true \
    -Dllvm=enabled \
    -Dshared-llvm=enabled \
    -Dvalgrind=enabled \
    -Dvideo-codecs=vc1dec,h264dec,h264enc,h265dec,h265enc \
    -Dtools=drm-shim,etnaviv,freedreno,panfrost \
    -Dzstd=enabled \
    -Dgallium-vdpau=enabled \
    -Dgallium-va=enabled \
    -Dgallium-xa=enabled \
    -Dgallium-xvmc=disabled \
    -Dgallium-omx=disabled \
    -Dgallium-opencl=disabled \
    -Dbuildtype=release \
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

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for mesa
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against mesa.

%files devel
%license docs/license.rst
%{_includedir}/GL/
%{_includedir}/EGL/
%{_includedir}/GLES/
%{_includedir}/GLES2/
%{_includedir}/GLES3/
%{_includedir}/KHR/
%{_includedir}/vulkan/
%{_includedir}/drm/
%{_includedir}/gbm.h
%{_includedir}/xatracker.h
%{multilibdir}/libGL.so
%{multilibdir}/libEGL.so
%{multilibdir}/libGLESv1_CM.so
%{multilibdir}/libGLESv2.so
%{multilibdir}/libgbm.so
%{multilibdir}/libxatracker.so
%{multilibdir}/libOSMesa.so
%{multilibdir}/libglapi.so
%{multilibdir}/pkgconfig/*.pc
%endif

%files
%license docs/license.rst
%doc README.md
%{multilibdir}/libGL.so.1*
%{multilibdir}/libEGL.so.1*
%{multilibdir}/libGLESv1_CM.so.1*
%{multilibdir}/libGLESv2.so.2*
%{multilibdir}/libgbm.so.1*
%{multilibdir}/libxatracker.so.2*
%{multilibdir}/libOSMesa.so.8*
%{multilibdir}/libglapi.so.0*
%{multilibdir}/dri/
%{_datadir}/dri/
%{_datadir}/vulkan/icd.d/
%{_datadir}/glvnd/egl_vendor.d/
%{_bindir}/mesa-*

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 26.3.0-1.m264
- Initial package for Maqui Linux 26.4
- Gallium drivers: iris, radeonsi, nouveau, virgl, llvmpipe, zink
- Vulkan drivers: intel, amd