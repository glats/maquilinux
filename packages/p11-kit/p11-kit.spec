%global source0_sha256 5fda95dc89964af32dbd8e01b139c166717cf96c4fee3d601bcd60bdb23d23c6
%global debug_package %{nil}

Name:           p11-kit
Version:        0.26.6
Release:        1.m264%{?dist}
Summary:        Library to load and enumerate PKCS#11 modules
License:        BSD-3-Clause
URL:            https://p11-glue.github.io/p11-glue/p11-kit.html
Source0:        https://github.com/p11-glue/p11-kit/releases/download/%{version}/p11-kit-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  libtasn1-devel
BuildRequires:  libffi-devel
BuildRequires:  maquilinux-macros
Requires:       libtasn1
Requires:       libffi
Requires:       maquilinux-macros
Provides:       p11-kit-devel = %{version}-%{release}

%description
p11-kit provides a library to load and enumerate PKCS#11 modules, and a
standard configuration setup for installing PKCS#11 modules in such a way
that they're discoverable.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%autosetup -n p11-kit-%{version}

%build
%if "%{_target_cpu}" == "i686"
mkdir -p build32
cd build32
CC="gcc -m32" CXX="g++ -m32" \
../configure \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/i386-linux-gnu \
    --libexecdir=/usr/lib/i386-linux-gnu/p11-kit \
    --sysconfdir=/etc \
    --disable-static \
    --disable-trust-module \
    --with-module-path=/usr/lib/i386-linux-gnu/pkcs11
make %{?_smp_mflags}
cd ..
%else
mkdir -p build
cd build
../configure \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/x86_64-linux-gnu \
    --libexecdir=/usr/lib/x86_64-linux-gnu/p11-kit \
    --sysconfdir=/etc \
    --disable-static \
    --disable-trust-module \
    --with-module-path=/usr/lib/x86_64-linux-gnu/pkcs11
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

# Create required directories
install -d -m 0755 %{buildroot}/etc/pkcs11/modules
install -d -m 0755 %{buildroot}/usr/lib/pkcs11

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | awk '
    $0 ~ "^/etc/pkcs11/" { print "%%config(noreplace) " $0; next }
    $0 ~ "^/usr/share/(man|info)/" { print $0 "*"; next }
                         { print }
' > %{_builddir}/p11-kit-files.list

%files -f %{_builddir}/p11-kit-files.list
%defattr(-,root,root,-)
%dir %attr(0755,root,root) /etc/pkcs11/modules
%dir %attr(0755,root,root) /usr/lib/pkcs11

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 0.26.6-1.m264
- Initial Maqui Linux release with m264 tag