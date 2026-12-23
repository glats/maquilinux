%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           gtk-doc
Version:        1.33.2
Release:        1.m264%{?dist}
Summary:        API documentation generator for GTK+ and GNOME
License:        GPL-2.0-or-later AND GFDL-1.1-no-invariants-or-later
URL:            https://www.gtk.org/gtk-doc/
Source0:        https://download.gnome.org/sources/gtk-doc/1.33/gtk-doc-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  python3
BuildRequires:  docbook-xsl
BuildRequires:  itstool
BuildRequires:  libxml2
BuildRequires:  libxslt
BuildRequires:  glib2-devel
BuildRequires:  gettext
BuildRequires:  yelp-tools

%description
gtk-doc is a tool for generating documentation from C source code comments.

%prep
%setup -q -n gtk-doc-%{version}

%build
./configure --prefix=%{_prefix} --disable-static
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}/usr/share/man/man1/gtkdoc-*.1

%files
%license COPYING
%doc AUTHORS NEWS README
%{_bindir}/gtkdoc-*
%{_datadir}/gtk-doc/
%{_datadir}/aclocal/gtk-doc.m4

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 1.33.2-1.m264
- Initial package for Maqui Linux 26.4