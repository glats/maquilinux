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

Name:           libSM
Version:        1.2.6
Release:        1.m264%{?dist}
Summary:        X.Org X11 Session Management library
License:        MIT
URL:            https://gitlab.freedesktop.org/xorg/lib/libsm
Source0:        https://xorg.freedesktop.org/archive/individual/lib/libSM-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  xorgproto
BuildRequires:  xtrans
BuildRequires:  libICE-devel
BuildRequires:  util-linux
BuildRequires:  xorg-util-macros
BuildRequires:  libtool

%if "%{_target_cpu}" == "x86_64"
Provides:       libSM.so.6()(64bit)
%endif

%description
X.Org X11 Session Management (SM) library.

%prep
%setup -q -n libSM-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --disable-static --disable-docs --with-libuuid --libdir=%{multilibdir}
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%configure --disable-static --disable-docs --with-libuuid --libdir=%{multilibdir}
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
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/libSM-all.list
test -s %{_builddir}/libSM-all.list

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
grep -E '^(/usr/include/|/usr/lib/x86_64-linux-gnu/[^/]+\.so$|/usr/lib/x86_64-linux-gnu/pkgconfig/)' %{_builddir}/libSM-all.list > %{_builddir}/libSM-devel.list || :
grep -F -x -v -f %{_builddir}/libSM-devel.list %{_builddir}/libSM-all.list > %{_builddir}/libSM-runtime.list
test -s %{_builddir}/libSM-devel.list
%else
cp %{_builddir}/libSM-all.list %{_builddir}/libSM-runtime.list
%endif
test -s %{_builddir}/libSM-runtime.list

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for libSM
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against libSM.

%files devel -f %{_builddir}/libSM-devel.list
%license COPYING
%endif

%files -f %{_builddir}/libSM-runtime.list
%license COPYING

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.2.6-1.m264
- Initial package for Maqui Linux 26.4
