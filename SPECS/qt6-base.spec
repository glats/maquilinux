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

Name:           qt6-base
Version:        6.8.1
Release:        1.m264%{?dist}
Summary:        Qt 6 base module
License:        LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only
URL:            https://www.qt.io/
Source0:        https://download.qt.io/official_releases/qt/6.8/%{version}/submodules/qtbase-everywhere-src-%{version}.tar.xz

BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  libxcb-devel
BuildRequires:  libX11-devel
BuildRequires:  libXext-devel
BuildRequires:  libXfixes-devel
BuildRequires:  libXrender-devel
BuildRequires:  libXi-devel
BuildRequires:  libXcursor-devel
BuildRequires:  libXinerama-devel
BuildRequires:  libXkbcommon-devel
BuildRequires:  wayland-devel
BuildRequires:  wayland-protocols
BuildRequires:  libdrm-devel
BuildRequires:  mesa-devel
BuildRequires:  vulkan-headers-devel
BuildRequires:  freetype-devel
BuildRequires:  fontconfig-devel
BuildRequires:  harfbuzz-devel
BuildRequires:  libpng-devel
BuildRequires:  libjpeg-turbo-devel
BuildRequires:  zlib-devel
BuildRequires:  zstd-devel
BuildRequires:  openssl-devel
BuildRequires:  dbus-devel
BuildRequires:  libudev-devel
BuildRequires:  libinput-devel
BuildRequires:  mtdev-devel
BuildRequires:  pcre2-devel
BuildRequires:  icu-devel
BuildRequires:  double-conversion-devel
BuildRequires:  libglvnd-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libQt6Core.so.6()(64bit)
Provides:       libQt6Gui.so.6()(64bit)
Provides:       libQt6Widgets.so.6()(64bit)
Provides:       libQt6Network.so.6()(64bit)
Provides:       libQt6DBus.so.6()(64bit)
Provides:       libQt6OpenGL.so.6()(64bit)
Provides:       libQt6OpenGLWidgets.so.6()(64bit)
Provides:       libQt6PrintSupport.so.6()(64bit)
%endif

%description
Qt 6 base module providing core, gui, widgets, network, dbus, and other fundamental classes.

%prep
%setup -q -n qtbase-everywhere-src-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%endif

cmake -B build -G Ninja \
    -DCMAKE_INSTALL_PREFIX=%{_prefix} \
    -DCMAKE_INSTALL_LIBDIR=%{multilibdir} \
    -DCMAKE_BUILD_TYPE=Release \
    -DQT_FEATURE_optimize_full=ON \
    -DQT_FEATURE_openssl=ON \
    -DQT_FEATURE_dbus=ON \
    -DQT_FEATURE_system_pcre2=ON \
    -DQT_FEATURE_system_zlib=ON \
    -DQT_FEATURE_system_zstd=ON \
    -DQT_FEATURE_system_libpng=ON \
    -DQT_FEATURE_system_libjpeg=ON \
    -DQT_FEATURE_system_freetype=ON \
    -DQT_FEATURE_system_harfbuzz=ON \
    -DQT_FEATURE_system_doubleconversion=ON \
    -DQT_FEATURE_system_pcre2=ON \
    -DQT_FEATURE_xcb=ON \
    -DQT_FEATURE_xkbcommon=ON \
    -DQT_FEATURE_wayland=ON \
    -DQT_FEATURE_opengl=ON \
    -DQT_FEATURE_opengles2=ON \
    -DQT_FEATURE_vulkan=ON \
    -DQT_FEATURE_egl=ON \
    -DQT_FEATURE_xcb_xlib=ON \
    -DQT_FEATURE_gtk3=OFF \
    -DQT_FEATURE_accessibility=ON \
    -DQT_FEATURE_system_sqlite=ON \
    -DQT_FEATURE_sqlite=ON \
    -DQT_FEATURE_sql=ON \
    -DQT_FEATURE_network=ON \
    -DQT_FEATURE_dbus=ON \
    -DQT_FEATURE_widgets=ON \
    -DQT_FEATURE_gui=ON \
    -DQT_FEATURE_testlib=ON \
    -DQT_FEATURE_concurrent=ON \
    -DQT_FEATURE_xml=ON \
    -DQT_FEATURE_printsupport=ON \
    -DQT_FEATURE_openglwidgets=ON \
    -DQT_FEATURE_sql_mysql=OFF \
    -DQT_FEATURE_sql_psql=OFF \
    -DQT_FEATURE_sql_odbc=OFF \
    -DQT_FEATURE_sql_ibase=OFF \
    -DQT_FEATURE_sql_tds=OFF \
    -DQT_FEATURE_sql_sqlite=ON \
    -DQT_FEATURE_sql_sqlite2=OFF \
    -DQT_FEATURE_example=OFF \
    -DQT_FEATURE_test=OFF \
    -DQT_FEATURE_developer_build=OFF \
    -DQT_FEATURE_docs=OFF

cmake --build build -- %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install build

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
rm -rf %{buildroot}%{_datadir}/qt6
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for qt6-base
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against qt6-base.

%files devel
%license LICENSES/*
%{_includedir}/qt6/
%{multilibdir}/libQt6*.so
%{multilibdir}/pkgconfig/Qt6*.pc
%{multilibdir}/cmake/Qt6*/
%{_datadir}/qt6/mkspecs/
%{_bindir}/qt6-*
%{_bindir}/moc
%{_bindir}/rcc
%{_bindir}/uic
%endif

%files
%license LICENSES/*
%doc README.md
%{multilibdir}/libQt6Core.so.6*
%{multilibdir}/libQt6Gui.so.6*
%{multilibdir}/libQt6Widgets.so.6*
%{multilibdir}/libQt6Network.so.6*
%{multilibdir}/libQt6DBus.so.6*
%{multilibdir}/libQt6OpenGL.so.6*
%{multilibdir}/libQt6OpenGLWidgets.so.6*
%{multilibdir}/libQt6PrintSupport.so.6*
%{_libdir}/qt6/plugins/
%{_datadir}/qt6/
%{_sysconfdir}/xdg/qt6/

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 6.8.1-1.m264
- Initial package for Maqui Linux 26.4