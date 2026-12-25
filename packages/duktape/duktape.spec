%global debug_package %{nil}

Name:           duktape
Version:        2.7.0
Release:        2.m264%{?dist}
Summary:        Embeddable Javascript engine
License:        MIT
URL:            https://duktape.org/
Source0:        https://duktape.org/duktape-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  maquilinux-macros

%description
Duktape is an embeddable ECMAScript E5/E5.1 engine with a focus on
portability and compact footprint.

%package devel
Summary:        Development files for duktape
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and pkg-config metadata for embedding duktape.

%prep
%autosetup -n duktape-%{version}

%build
%if "%{_target_cpu}" == "i686"
make -f Makefile.sharedlibrary \
    CC="gcc -m32" \
    AR="ar" \
    INSTALL_PREFIX=%{buildroot}%{_prefix} \
    LIBDIR=/lib/i386-linux-gnu
%else
make -f Makefile.sharedlibrary \
    INSTALL_PREFIX=%{buildroot}%{_prefix} \
    LIBDIR=/lib/x86_64-linux-gnu
make -f Makefile.cmdline duk
%endif

%install
rm -rf %{buildroot}

%if "%{_target_cpu}" == "i686"
make -f Makefile.sharedlibrary install \
    INSTALL_PREFIX=%{buildroot}%{_prefix} \
    LIBDIR=/lib/i386-linux-gnu
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{_libdir}/pkgconfig
rm -rf %{buildroot}/usr/lib/i386-linux-gnu/pkgconfig
%else
make -f Makefile.sharedlibrary install \
    INSTALL_PREFIX=%{buildroot}%{_prefix} \
    LIBDIR=/lib/x86_64-linux-gnu
make -f Makefile.cmdline duk
install -D -m 0755 duk %{buildroot}%{_bindir}/duk
install -D -m 0644 src/duktape.h %{buildroot}%{_includedir}/duktape.h
install -D -m 0644 src/duk_config.h %{buildroot}%{_includedir}/duk_config.h
%endif

find %{buildroot} -name '*.a' -delete

%files
%license LICENSE.txt
%doc README.rst
%if "%{_target_cpu}" == "i686"
/usr/lib/i386-linux-gnu/libduktape.so.*
/usr/lib/i386-linux-gnu/libduktaped.so.*
%else
/usr/lib/x86_64-linux-gnu/libduktape.so.*
/usr/lib/x86_64-linux-gnu/libduktaped.so.*
%{_bindir}/duk
%endif

%files devel
%if "%{_target_cpu}" != "i686"
%{_includedir}/duktape.h
%{_includedir}/duk_config.h
/usr/lib/x86_64-linux-gnu/libduktape.so
/usr/lib/x86_64-linux-gnu/libduktaped.so
/usr/lib/x86_64-linux-gnu/pkgconfig/duktape.pc
%endif

%changelog
* Mon Dec 21 2026 Maqui Linux <info@maquilinux.org> - 2.7.0-2.m264
- Build from the upstream shared-library and cmdline makefiles; the tarball
  has no configure script.

* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 2.7.0-1.m264
- Initial Maqui Linux release with m264 tag
