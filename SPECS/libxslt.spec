%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global source0_sha256 5a3d6b383ca5afc235b171118e90f5ff6aa27e9fea3303065231a6d403f0183a

Name:           libxslt
Version:        1.1.43
Release:        1.m264%{?dist}
Summary:        XSLT transformation library
License:        MIT
URL:            https://gitlab.gnome.org/GNOME/libxslt
ExclusiveArch:  x86_64
Source0:        https://download.gnome.org/sources/libxslt/1.1/libxslt-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  libxml2-devel >= 2.6.27
BuildRequires:  libtool
BuildRequires:  zlib-devel

%description
libxslt provides the XSLT 1.0 transformation library libxslt and its
EXSLT extension library libexslt, together with the xsltproc tool.

%package devel
Summary:        Development files for libxslt
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers, the pkg-config files and the linker files for developing
against libxslt and libexslt.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n libxslt-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
export XML_CONFIG=%{_bindir}/xml2-config
%configure --libdir=%{multilibdir} --disable-static --without-python --without-crypto
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%files
%license Copyright
%doc AUTHORS NEWS
%{_bindir}/xsltproc
%{_bindir}/xslt-config
%{multilibdir}/libxslt.so.1*
%{multilibdir}/libexslt.so.0*
%{multilibdir}/xsltConf.sh
%{_mandir}/man1/xsltproc.1*
%{_mandir}/man3/libexslt.3*
%{_mandir}/man3/libxslt.3*
%{_datadir}/gtk-doc/html/libxslt/
%{_docdir}/libxslt/tutorial/
%{_docdir}/libxslt/tutorial2/
%{_docdir}/libxslt/xsltproc.html
%{_datadir}/gtk-doc/html/libexslt/

%files devel
%{_includedir}/libxslt/
%{_includedir}/libexslt/
%{multilibdir}/libxslt.so
%{multilibdir}/libexslt.so
%{multilibdir}/pkgconfig/libxslt.pc
%{multilibdir}/pkgconfig/libexslt.pc
%{multilibdir}/cmake/libxslt/

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.1.43-1.m264
- Initial package for Maqui Linux 26.4
