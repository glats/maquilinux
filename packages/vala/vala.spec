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

Name:           vala
Version:        0.56.17
Release:        1.m264%{?dist}
Summary:        C# like language for the GObject system
License:        LGPL-2.1-or-later
URL:            https://wiki.gnome.org/Projects/Vala
Source0:        https://download.gnome.org/sources/vala/0.56/vala-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  glib2-devel
BuildRequires:  gobject-introspection-devel
BuildRequires:  python3

%description
Vala is a programming language that uses modern high-level abstractions
without imposing additional runtime requirements and without using a
different ABI compared to applications and libraries written in C.

%prep
%setup -q -n vala-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
export PKG_CONFIG_LIBDIR="/usr/lib/i386-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%else
export PKG_CONFIG_LIBDIR="/usr/lib/x86_64-linux-gnu/pkgconfig:/usr/lib/pkgconfig:/usr/share/pkgconfig"
%endif
./configure --prefix=%{_prefix} --libdir=%{multilibdir} --disable-valadoc
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{multilibdir}/pkgconfig
%endif

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for vala
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and libraries for developing against vala.

%files devel
%license COPYING
%{_includedir}/vala-0.56/
%{multilibdir}/libvala-*.so
%{multilibdir}/pkgconfig/libvala-*.pc
%{multilibdir}/pkgconfig/vapigen-*.pc
%{multilibdir}/pkgconfig/vapigen.pc
%{_datadir}/vala/
%{_datadir}/devhelp/books/vala-*/
%endif

%files
%license COPYING
%doc NEWS README.md
%{_bindir}/vala*
%{_bindir}/vapigen
%{_bindir}/vapigen-0.56
%{_datadir}/vala-0.56/
%{_datadir}/aclocal/
%{_mandir}/man1/vala*.1*
%{_mandir}/man1/vapigen*.1*
%{multilibdir}/libvala-*.so*
%{multilibdir}/pkgconfig/libvala-*.pc
%{multilibdir}/pkgconfig/vapigen-*.pc
%{multilibdir}/vala-0.56/

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 0.56.17-1.m264
- Build with autotools and package Vala tools and development files

* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 0.56.17-1.m264
- Initial package for Maqui Linux 26.4