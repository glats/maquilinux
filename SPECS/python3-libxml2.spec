%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global multilibdir /usr/lib/%{_target_cpu}-linux-gnu
%global python3_sitelib /usr/lib/python3.14/site-packages

Name:           python3-libxml2
Version:        2.15.1
Release:        1.m264%{?dist}
Summary:        Python bindings for libxml2
License:        MIT
URL:            https://gitlab.gnome.org/GNOME/libxml2
ExclusiveArch:  x86_64
Source0:        https://download.gnome.org/sources/libxml2/2.15/libxml2-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  python3-devel
BuildRequires:  zlib-devel
Requires:       python3
Requires:       libxml2 = %{version}

%description
python3-libxml2 provides the libxml2 and libxml2mod Python modules built from
the libxml2 source release, for tools such as itstool.

%prep
%setup -q -n libxml2-%{version}

%build
export PKG_CONFIG_LIBDIR="%{multilibdir}/pkgconfig:%{_prefix}/lib/pkgconfig:%{_datadir}/pkgconfig"
export PYTHON=%{_bindir}/python3
./configure \
    --prefix=%{_prefix} \
    --libdir=%{multilibdir} \
    --disable-static \
    --with-python \
    --without-lzma \
    --without-icu \
    --without-readline \
    --without-schematron \
    --with-zlib
make %{?_smp_mflags}

%install
make -C python DESTDIR=%{buildroot} install
rm -f %{buildroot}%{python3_sitelib}/*.la
rm -f %{buildroot}%{_datadir}/info/dir
cd %{buildroot}
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort > %{_builddir}/python3-libxml2-files.list
test -s %{_builddir}/python3-libxml2-files.list
grep -Eq '/libxml2mod(\.cpython-[^/]*)?\.so$' %{_builddir}/python3-libxml2-files.list

%files -f %{_builddir}/python3-libxml2-files.list
%license Copyright

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 2.15.1-1.m264
- Initial package for Maqui Linux 26.4
