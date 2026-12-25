%global source0_sha256 a10d591825251e070f74c98df3daad195def4ed81b4a2de16169026aea33f6c8

%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

Name:           rsync
Version:        3.5.2
Release:        1.m264%{?dist}
Summary:        Fast incremental file transfer tool
License:        GPL-3.0-or-later
URL:            https://rsync.samba.org/
ExclusiveArch:  x86_64
Source0:        https://download.samba.org/pub/rsync/src/rsync-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  zlib-devel
BuildRequires:  popt-devel
BuildRequires:  openssl-devel
BuildRequires:  lz4-devel
BuildRequires:  zstd-devel
BuildRequires:  acl-devel
BuildRequires:  attr

%description
rsync copies and synchronizes files locally or over a remote shell or daemon,
transferring only the differences between source and destination.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n rsync-%{version}

%build
%configure \
    --without-included-popt \
    --without-included-zlib \
    --disable-xxhash \
    --disable-md2man \
    --disable-idn
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install

%files
%license COPYING
%doc NEWS.md README.md
%{_bindir}/rsync
%{_bindir}/rsync-ssl
%{_mandir}/man1/rsync.1*
%{_mandir}/man1/rsync-ssl.1*
%{_mandir}/man5/rsyncd.conf.5*

%changelog
* Tue Dec 22 2026 Maqui Linux <info@maquilinux.org> - 3.5.2-1.m264
- Initial package for Maqui Linux 26.4
