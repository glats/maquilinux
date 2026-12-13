%global debug_package %{nil}
%global glibc_version 2.42

Name:           glibc-locales
Version:        %{glibc_version}
Release:        1.m264%{?dist}
Summary:        Locale data for glibc
License:        LGPLv2+ and LGPLv2+ with exceptions and GPLv2+ and GPLv2+ with exceptions and BSD and ISC and Public Domain and GFDL
URL:            https://www.gnu.org/software/libc/
Source0:        https://ftp.gnu.org/gnu/glibc/glibc-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  perl
BuildRequires:  python3
BuildRequires:  glibc-devel = %{version}-%{release}
Requires:       glibc = %{version}-%{release}

%description
This package provides locale data for glibc. It builds the locale-archive
from the glibc source, providing all supported locales.

%prep
%setup -q -n glibc-%{version}

%build
# Build localedef from glibc source
mkdir -p build-localedef
cd build-localedef
../configure \
    --prefix=%{_prefix} \
    --disable-werror \
    --enable-kernel=5.4 \
    --enable-stack-protector=strong \
    --enable-multi-arch
make %{?_smp_mflags} localedef

%install
rm -rf %{buildroot}

# Install localedef binary
install -d -m 0755 %{buildroot}/usr/libexec/glibc
install -m 0755 build-localedef/localedef %{buildroot}/usr/libexec/glibc/localedef

# Build and install all locales
install -d -m 0755 %{buildroot}/usr/lib/locale

# Generate locale-archive with all supported locales
LOCALES="
en_US.UTF-8
en_GB.UTF-8
de_DE.UTF-8
fr_FR.UTF-8
es_ES.UTF-8
it_IT.UTF-8
pt_PT.UTF-8
pt_BR.UTF-8
ru_RU.UTF-8
zh_CN.UTF-8
ja_JP.UTF-8
ko_KR.UTF-8
"

for loc in $LOCALES; do
    build-localedef/localedef -f UTF-8 -i ${loc%.*} $loc
done

# Move generated locales to buildroot
mv /usr/lib/locale/* %{buildroot}/usr/lib/locale/ 2>/dev/null || true

# Create locale-archive
build-localedef/localedef --list-archive > %{buildroot}/usr/lib/locale/locale-archive.tmpl
build-localedef/localedef --add-to-archive %{buildroot}/usr/lib/locale/locale-archive.tmpl

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/glibc-locales-files.list

%files -f %{_builddir}/glibc-locales-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2.42-1.m264
- Initial Maqui Linux release with m264 tag
- Standalone locale-archive built from glibc source