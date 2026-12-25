%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}
%global python3_sitelib /usr/lib/python3.14/site-packages

Name:           xcb-proto
Version:        1.17.0
Release:        1.m264%{?dist}
Summary:        XML-XCB protocol descriptions for libxcb
License:        MIT
URL:            https://xcb.freedesktop.org/
Source0:        https://xorg.freedesktop.org/archive/individual/xcb/xcb-proto-%{version}.tar.gz

BuildRequires:  pkgconf
BuildRequires:  python3
BuildRequires:  libxslt

%description
The X protocol C-language Binding (XCB) protocol descriptions in XML format,
used by libxcb for code generation.

%prep
%setup -q -n xcb-proto-%{version}

%build
./configure --prefix=%{_prefix} --disable-static
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install

%files
%license COPYING
%doc README.md
%{_datadir}/xcb/
%{_datadir}/pkgconfig/xcb-proto.pc
%{python3_sitelib}/xcbgen/

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.17.0-1.m264
- Initial package for Maqui Linux 26.4