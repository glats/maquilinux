%global source0_sha256 588e431f77327c39031ffbb8843c0e3bc122c211374485fa87dc5f3faff24061
%global debug_package %{nil}

Name:           icu
Version:        77.1
Release:        1.m264%{?dist}
Summary:        International Components for Unicode
License:        Unicode-3.0
URL:            https://icu.unicode.org/
Source0:        https://github.com/unicode-org/icu/releases/download/release-77-1/icu4c-77_1-src.tgz

BuildRequires:  gcc
BuildRequires:  gcc-c++
BuildRequires:  make
BuildRequires:  maquilinux-macros
Requires:       maquilinux-macros
Provides:       icu-devel = %{version}-%{release}
Provides:       libicu = %{version}-%{release}
Provides:       libicu-devel = %{version}-%{release}

%description
ICU is a mature library providing Unicode and globalization support for
software applications, including collation, formatting and text boundary
analysis.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n icu

%build
mkdir -p build
cd build
../source/configure \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/%{_arch}-linux-gnu \
    --disable-static \
    --disable-samples \
    --disable-tests
make %{?_smp_mflags}
cd ..

%install
rm -rf %{buildroot}
cd build
make DESTDIR=%{buildroot} install
cd ..

find %{buildroot} -name '*.la' -delete
find %{buildroot} -name '*.a' -delete

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | sed -E 's#^(/usr/share/(man|info)/.*)$#\1*#' > %{_builddir}/icu-files.list

%files -f %{_builddir}/icu-files.list
%defattr(-,root,root,-)

%changelog
* Tue Dec 22 2026 Maqui Linux <info@maquilinux.org> - 77.1-1.m264
- Initial Maqui Linux release with m264 tag
