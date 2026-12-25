Name:           font-util
Version:        1.4.1
Release:        1.m264%{?dist}
Summary:        X.Org font utilities and pkg-config metadata

%define debug_package        %{nil}
%define __debug_install_post %{nil}
%define __os_install_post    %{nil}

License:        MIT
URL:            https://www.x.org/
Source0:        https://www.x.org/releases/individual/font/font-util-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  pkgconf
BuildRequires:  xorg-util-macros

%description
font-util provides tools and pkg-config metadata used when building the
X.Org font packages, including ucs2any and bdftruncate.

%prep
%setup -q -n font-util-%{version}

%build
%configure
make %{?_smp_mflags}

%install
rm -rf %{buildroot}
make DESTDIR=%{buildroot} install

%files
%license COPYING
%{_bindir}/bdftruncate
%{_bindir}/ucs2any
%{_datadir}/fonts/X11/util/
%{_libdir}/pkgconfig/fontutil.pc
%{_datadir}/aclocal/fontutil.m4
%{_mandir}/man1/*.1*

%changelog
* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 1.4.1-1.m264
- Initial package for Maqui Linux 26.4
