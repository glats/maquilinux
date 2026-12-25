%global source0_sha256 503573391cfea3e1fca0b7ea0011c887f87f49cf2a97db9a54f92094e604b82b
%global source1_sha256 b3d1e0e0ae9bc7ffed65c0042d7c68bdb903368aa6b918f94572453c6ea874dc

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

Name:           cracklib
Version:        2.10.4
Release:        1.m264%{?dist}
Summary:        Password checking library
License:        LGPL-2.1-or-later
URL:            https://github.com/cracklib/cracklib
Source0:        https://github.com/cracklib/cracklib/releases/download/v%{version}/cracklib-%{version}.tar.xz
Source1:        https://github.com/cracklib/cracklib/releases/download/v%{version}/cracklib-words-%{version}.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  xz
BuildRequires:  zlib-devel

%if "%{_target_cpu}" == "x86_64"
Provides:       libcrack.so.2()(64bit)
%endif

%if %{enable_devel}
%package devel
Summary:        Development files for cracklib
Requires:       %{name}%{?_isa} = %{version}-%{release}

%description devel
Headers and the unversioned shared library symlink for developing against
cracklib.
%endif

%description
CrackLib tests passwords against a dictionary to determine whether they are
weak, and ships the dictionary tools and a word list compiled into the default
password dictionary.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
echo "%{source1_sha256}  %{SOURCE1}" | sha256sum -c -
%setup -q -n cracklib-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
export CXX="g++ -m32"
CONFIG_HOST=--host=i686-pc-linux-gnu
%else
CONFIG_HOST=""
%endif
%configure \
    --libdir=%{multilibdir} \
    --disable-static \
    --without-python \
    ${CONFIG_HOST}
make %{?_smp_mflags}

%install
make DESTDIR=%{buildroot} install
rm -f %{buildroot}%{multilibdir}/*.la

%if "%{_target_cpu}" == "x86_64"
export LD_LIBRARY_PATH=%{buildroot}%{multilibdir}
xz -dc %{SOURCE1} | %{buildroot}%{_sbindir}/cracklib-format | %{buildroot}%{_sbindir}/cracklib-packer %{buildroot}%{_datadir}/cracklib/pw_dict
test -s %{buildroot}%{_datadir}/cracklib/pw_dict.pwd
%endif

%if "%{_target_cpu}" == "i686"
rm -rf %{buildroot}%{_includedir}
rm -rf %{buildroot}%{_bindir}
rm -rf %{buildroot}%{_sbindir}
rm -rf %{buildroot}%{_mandir}
rm -rf %{buildroot}%{_datadir}
%endif

cd %{buildroot}
%if "%{_target_cpu}" == "i686"
find .%{multilibdir} \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort -u > %{_builddir}/cracklib-files.list
%else
find . \( -type f -o -type l \) | sed 's|^\.||' | LC_ALL=C sort -u > %{_builddir}/cracklib-all.list
grep -E '^(/usr/include/|%{multilibdir}/[^/]+\.so$)' %{_builddir}/cracklib-all.list > %{_builddir}/cracklib-devel.list
grep -F -x -v -f %{_builddir}/cracklib-devel.list %{_builddir}/cracklib-all.list > %{_builddir}/cracklib-runtime.list
test -s %{_builddir}/cracklib-devel.list
test -s %{_builddir}/cracklib-runtime.list
%endif

%if "%{_target_cpu}" == "i686"
%files -f %{_builddir}/cracklib-files.list
%defattr(-,root,root,-)
%else
%files -f %{_builddir}/cracklib-runtime.list
%defattr(-,root,root,-)
%license COPYING.LIB
%doc README NEWS

%files devel -f %{_builddir}/cracklib-devel.list
%defattr(-,root,root,-)
%endif

%post -p %{_sbindir}/ldconfig

%postun -p %{_sbindir}/ldconfig

%changelog
* Tue Dec 22 2026 Maqui Linux <info@maquilinux.org> - 2.10.4-1.m264
- Initial package for Maqui Linux 26.4
