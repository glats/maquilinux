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

Name:           freetype
Version:        2.13.0
Release:        1.m264%{?dist}
Summary:        Free and portable font rendering engine
License:        FTL
URL:            https://www.freetype.org/
Source0:        https://download.savannah.gnu.org/releases/freetype/freetype-%{version}.tar.xz

BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  libpng-devel
BuildRequires:  zlib-devel
BuildRequires:  bzip2-devel
BuildRequires:  brotli-devel
BuildRequires:  harfbuzz-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libfreetype.so.6()(64bit)
%endif

%description
FreeType is a free, high-quality, and portable font rendering engine.

%prep
%setup -q -n freetype-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Dbrotli=enabled -Dharfbuzz=enabled -Dzlib=enabled -Dbzip2=enabled -Dpng=enabled
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%meson -Dbrotli=enabled -Dharfbuzz=enabled -Dzlib=enabled -Dbzip2=enabled -Dpng=enabled
%endif
%meson_build

%install
%meson_install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for freetype
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against freetype.

%files devel
%license LICENSE.TXT
%{_includedir}/freetype2/
%{multilibdir}/libfreetype.so
%{multilibdir}/pkgconfig/freetype2.pc
%endif

%files
%license LICENSE.TXT
%doc README.md
%{multilibdir}/libfreetype.so.6*
%{_bindir}/freetype-config

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2.13.0-1.m264
- Initial package for Maqui Linux 26.4