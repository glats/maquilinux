%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%global source0_sha256 42b7c2cee268f71d7e1c1ad4f69bcda0ecd65578a96722187c6b76378d26ba0a

Name:           mate-common
Version:        1.28.0
Release:        1.m264%{?dist}
Summary:        Common build macros and scripts for the MATE desktop
License:        GPL-3.0-or-later
URL:            https://mate-desktop.org/
BuildArch:      noarch
Source0:        https://github.com/mate-desktop/mate-common/releases/download/v%{version}/mate-common-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  autoconf
BuildRequires:  automake

%description
mate-common provides the autoconf macros, the mate-autogen script and the
XML documentation helpers shared by the MATE desktop modules.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n mate-common-%{version}

%build
%configure
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install

%files
%license COPYING
%doc README
%{_bindir}/mate-autogen
%{_bindir}/mate-doc-common
%{_datadir}/aclocal/mate-common.m4
%{_datadir}/aclocal/mate-compiler-flags.m4
%{_datadir}/aclocal/mate-code-coverage.m4
%{_datadir}/mate-common/
%{_mandir}/man1/mate-autogen.1*
%{_mandir}/man1/mate-doc-common.1*

%changelog
* Sat Dec 19 2026 Maqui Linux <info@maquilinux.org> - 1.28.0-1.m264
- Initial package for Maqui Linux 26.4
