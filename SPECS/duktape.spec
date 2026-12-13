%global debug_package %{nil}

Name:           duktape
Version:        2.7.0
Release:        1.m264%{?dist}
Summary:        Embeddable Javascript engine
License:        MIT
URL:            https://duktape.org/
Source0:        https://duktape.org/duktape-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  maquilinux-macros
Requires:       maquilinux-macros

%description
Duktape is an embeddable ECMAScript E5/E5.1 engine with a focus on
portability and compact footprint.

%prep
%autosetup -n duktape-%{version}

%build
%if "%{_target_cpu}" == "i686"
mkdir -p build32
cd build32
CC="gcc -m32" \
../configure \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/i386-linux-gnu \
    --disable-static
make %{?_smp_mflags}
cd ..
%else
mkdir -p build
cd build
../configure \
    --prefix=%{_prefix} \
    --libdir=/usr/lib/x86_64-linux-gnu \
    --disable-static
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

# Remove static libraries
find %{buildroot} -name '*.a' -delete

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/duktape-files.list

%files -f %{_builddir}/duktape-files.list
%defattr(-,root,root,-)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2.7.0-1.m264
- Initial Maqui Linux release with m264 tag