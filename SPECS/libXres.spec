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

Name:           libXres
Version:        1.2.2
Release:        1.m264%{?dist}
Summary:        X.Org X11 Resource extension library
License:        MIT
URL:            https://gitlab.freedesktop.org/xorg/lib/libxres
Source0:        https://xorg.freedesktop.org/archive/individual/lib/libXres-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  xorgproto
BuildRequires:  libX11-devel
BuildRequires:  libXext-devel
BuildRequires:  xorg-util-macros
BuildRequires:  libtool

%if "%{_target_cpu}" == "x86_64"
Provides:       libXRes.so.1()(64bit)
%endif

%description
X.Org X11 Resource extension (XRes) library.

%prep
%setup -q -n libXres-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --disable-static  --libdir=%{multilibdir}
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --disable-static  --libdir=%{multilibdir}
%endif
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/libXres-all.list
test -s %{_builddir}/libXres-all.list

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
grep -E '^(/usr/include/|/usr/lib/x86_64-linux-gnu/[^/]+\.so$|/usr/lib/x86_64-linux-gnu/pkgconfig/)' %{_builddir}/libXres-all.list > %{_builddir}/libXres-devel.list || :
grep -F -x -v -f %{_builddir}/libXres-devel.list %{_builddir}/libXres-all.list > %{_builddir}/libXres-runtime.list
test -s %{_builddir}/libXres-devel.list
%else
cp %{_builddir}/libXres-all.list %{_builddir}/libXres-runtime.list
%endif
test -s %{_builddir}/libXres-runtime.list

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for libXres
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libXres.

%files devel -f %{_builddir}/libXres-devel.list
%license COPYING
%endif

%files -f %{_builddir}/libXres-runtime.list
%license COPYING

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.2.2-1.m264
- Initial package for Maqui Linux 26.4
