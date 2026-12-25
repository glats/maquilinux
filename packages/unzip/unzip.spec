Name:           unzip
Version:        6.0
Release:        1.m264%{?dist}
Summary:        Extraction utility for archives compressed in .zip format

%define debug_package        %{nil}
%define __debug_install_post %{nil}
%define __os_install_post    %{nil}

License:        BSD-3-Clause
URL:            https://sourceforge.net/projects/infozip/
Source0:        unzip60.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  bzip2-devel

Provides:       unzip

%description
unzip is a utility that extracts and lists files from archives created by
PKZIP or by the zip command.

%prep
%setup -q -n unzip60

# The bundled K&R prototypes for gmtime and localtime conflict with modern
# libc declarations; they are redundant because time.h already declares them.
sed -i '/struct tm \*gmtime(), \*localtime();/d' unix/unxcfg.h

%build
make -f unix/Makefile unzips \
    CC="%{__cc}" \
    LD="%{__cc}" \
    CF="%{optflags} -I. -DUNIX -DDIRENT -D_FILE_OFFSET_BITS=64 -DLARGEFILE_SOURCE"

%install
rm -rf %{buildroot}
install -D -m 0755 unzip %{buildroot}%{_bindir}/unzip
ln -s unzip %{buildroot}%{_bindir}/zipinfo
install -D -m 0755 unix/zipgrep %{buildroot}%{_bindir}/zipgrep
install -D -m 0644 man/unzip.1 %{buildroot}%{_mandir}/man1/unzip.1
install -D -m 0644 man/zipinfo.1 %{buildroot}%{_mandir}/man1/zipinfo.1
install -D -m 0644 man/zipgrep.1 %{buildroot}%{_mandir}/man1/zipgrep.1

%files
%license LICENSE
%{_bindir}/unzip
%{_bindir}/zipinfo
%{_bindir}/zipgrep
%{_mandir}/man1/unzip.1*
%{_mandir}/man1/zipinfo.1*
%{_mandir}/man1/zipgrep.1*

%changelog
* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 6.0-1.m264
- Initial package for Maqui Linux 26.4
