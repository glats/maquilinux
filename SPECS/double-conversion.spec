%global source0_sha256 fe54901055c71302dcdc5c3ccbe265a6c191978f3761ce1414d0895d6b0ea90e
%global debug_package %{nil}

Name:           double-conversion
Version:        3.3.1
Release:        1.m264%{?dist}
Summary:        Efficient binary-decimal and decimal-binary conversion routines
License:        BSD-3-Clause
URL:            https://github.com/google/double-conversion
Source0:        https://github.com/google/double-conversion/archive/refs/tags/v%{version}.tar.gz#/double-conversion-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  gcc-c++
BuildRequires:  cmake
BuildRequires:  ninja
BuildRequires:  maquilinux-macros
Requires:       maquilinux-macros
Provides:       double-conversion-devel = %{version}-%{release}

%description
Double-conversion provides binary-decimal and decimal-binary routines for
IEEE doubles.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q -n double-conversion-%{version}

%build
cmake -B build -G Ninja \
    -DCMAKE_INSTALL_PREFIX=%{_prefix} \
    -DCMAKE_INSTALL_LIBDIR=lib/%{_arch}-linux-gnu \
    -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_SHARED_LIBS=ON \
    -DBUILD_TESTING=OFF \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5
cmake --build build

%install
rm -rf %{buildroot}
DESTDIR=%{buildroot} cmake --install build

find %{buildroot} -name '*.a' -delete

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort > %{_builddir}/double-conversion-files.list

%files -f %{_builddir}/double-conversion-files.list
%defattr(-,root,root,-)

%changelog
* Tue Dec 22 2026 Maqui Linux <info@maquilinux.org> - 3.3.1-1.m264
- Initial Maqui Linux release with m264 tag
