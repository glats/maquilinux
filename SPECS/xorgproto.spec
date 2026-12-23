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

Name:           xorgproto
Version:        2024.1
Release:        1.m264%{?dist}
Summary:        X.Org Protocol Headers
License:        MIT
URL:            https://gitlab.freedesktop.org/xorg/proto/xorgproto
Source0:        https://www.x.org/releases/individual/proto/xorgproto-%{version}.tar.xz

BuildRequires:  pkgconf
BuildRequires:  xorg-util-macros
BuildRequires:  gettext
BuildRequires:  perl

%description
X.Org combined protocol headers.

%prep
%setup -q -n xorgproto-%{version}

%build
%configure --disable-static --libdir=%{multilibdir}

%install
make DESTDIR=%{buildroot} install

%if "%{_target_cpu}" == "x86_64" && 0%{?enable_devel}
%package devel
Summary:        Development files for xorgproto
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers for developing against xorgproto.

%files devel
%license COPYING-*
%{_includedir}/
%endif

%files
%license COPYING-*
%{_datadir}/pkgconfig/

%changelog
* Thu Dec 17 2026 Maqui Linux <info@maquilinux.org> - 2024.1-1.m264
- Initial package for Maqui Linux 26.4