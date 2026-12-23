%global source0_sha256 7e2d258071f5db9620aa7ff34259331d004f7beafa3eb18560cfaf60acfbf02a
%global debug_package %{nil}

Name:           gnutls
Version:        3.8.14
Release:        1.m264%{?dist}
Summary:        GNU Transport Layer Security (TLS) Library
License:        GPL-3.0-or-later AND LGPL-2.1-or-later
URL:            https://www.gnutls.org/
Source0:        https://www.gnupg.org/ftp/gcrypt/gnutls/v3.8/gnutls-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  libtasn1-devel
BuildRequires:  libunistring-devel
BuildRequires:  nettle-devel
BuildRequires:  p11-kit-devel
BuildRequires:  maquilinux-macros
Requires:       libtasn1
Requires:       libunistring
Requires:       nettle
Requires:       p11-kit
Requires:       maquilinux-macros
Provides:       gnutls-devel = %{version}-%{release}

%description
GnuTLS is a secure communications library implementing the SSL, TLS and
DTLS protocols and technologies around them.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%autosetup -n gnutls-%{version}

%build
%if "%{_target_cpu}" == "i686"
mkdir -p build32
cd build32
CC="gcc -m32" CXX="g++ -m32" \
../configure \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/i386-linux-gnu \
    --sysconfdir=/etc \
    --disable-static \
    --disable-guile \
    --disable-doc \
    --disable-tests \
    --enable-local-libopts \
    --with-default-trust-store-file=/etc/pki/tls/certs/ca-bundle.crt
make %{?_smp_mflags}
cd ..
%else
mkdir -p build
cd build
../configure \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/x86_64-linux-gnu \
    --sysconfdir=/etc \
    --disable-static \
    --disable-guile \
    --disable-doc \
    --disable-tests \
    --enable-local-libopts \
    --with-default-trust-store-file=/etc/pki/tls/certs/ca-bundle.crt
make %{?_smp_mflags}
cd ..
%endif

%install
rm -rf %{buildroot}

%if "%{_target_cpu}" == "i686"
cd build32
make DESTDIR=%{buildroot} install
cd ..
%else
cd build
make DESTDIR=%{buildroot} install
cd ..
%endif

# Remove static libraries and .la files
find %{buildroot} -name '*.la' -delete
find %{buildroot} -name '*.a' -delete
rm -f %{buildroot}%{_infodir}/dir

# Remove guile bindings
rm -rf %{buildroot}/usr/share/guile

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | sed -E 's#^(/usr/share/(man|info)/.*)$#\1*#' > %{_builddir}/gnutls-files.list

%files -f %{_builddir}/gnutls-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 3.8.14-1.m264
- Initial Maqui Linux release with m264 tag