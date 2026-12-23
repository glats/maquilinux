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

Name:           libglvnd
Version:        1.7.1
Release:        1.m264%{?dist}
Summary:        Vendor-neutral OpenGL dispatch library
License:        MIT
URL:            https://gitlab.freedesktop.org/glvnd/libglvnd
Source0:        https://gitlab.freedesktop.org/glvnd/libglvnd/-/archive/v%{version}/libglvnd-v%{version}.tar.bz2

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  python3
BuildRequires:  xorgproto
BuildRequires:  libX11-devel
BuildRequires:  libXext-devel

%description
libglvnd is a vendor-neutral dispatch layer for arbitrating OpenGL API calls
between multiple vendors.

%prep
%setup -q -n libglvnd-v%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%endif
meson setup build --prefix=/usr --libdir=%{multilibdir} --buildtype=release --wrap-mode=nofallback -Dx11=enabled -Dglx=enabled
meson compile -C build

%install
DESTDIR=%{buildroot} meson install -C build

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for libglvnd
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libglvnd.

%files devel
%{_includedir}/EGL/
%{_includedir}/GL/
%{_includedir}/GLES/
%{_includedir}/GLES2/
%{_includedir}/GLES3/
%{_includedir}/KHR/
%{_includedir}/glvnd/
%{multilibdir}/*.so
%{multilibdir}/pkgconfig/*.pc
%endif

%files
%{multilibdir}/libEGL.so.*
%{multilibdir}/libGL.so.*
%{multilibdir}/libGLX.so.*
%{multilibdir}/libGLdispatch.so.*
%{multilibdir}/libOpenGL.so.*
%{multilibdir}/libGLESv1_CM.so.*
%{multilibdir}/libGLESv2.so.*

%changelog
* Fri Dec 18 2026 Maqui Linux <info@maquilinux.org> - 1.7.1-1.m264
- Initial package for Maqui Linux 26.4