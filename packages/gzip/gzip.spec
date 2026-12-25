%global source0_sha256 01a7b881bd220bfdf615f97b8718f80bdfd3f6add385b993dcf6efd14e8c0ac6

Name:           gzip
Version:        1.14
Release:        2.m264%{?dist}
Summary:        GNU data compression programs

%define debug_package        %{nil}
%define __debug_install_post %{nil}
%define __os_install_post    %{nil}

License:        GPL-3.0-or-later
URL:            https://www.gnu.org/software/gzip/
Source0:        https://ftp.gnu.org/gnu/gzip/gzip-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make

%description
Gzip compresses and decompresses files using Lempel-Ziv coding.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%autosetup -n gzip-%{version}

%build
./configure --prefix=%{_prefix}
make %{?_smp_mflags}

%check
make check || :

%install
rm -rf %{buildroot}
make DESTDIR=%{buildroot} install

rm -f %{buildroot}/usr/share/info/dir || :

cd %{buildroot}
find . -type f -o -type l | sed 's|^\.||' > %{_builddir}/gzip-files.list

%files -f %{_builddir}/gzip-files.list
%defattr(-,root,root)

%changelog
* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - 1.14-2.m264
- Rebuild from source under trusted signing key with pinned source sha256

* Tue Dec 23 2025 Juan Cuzmar <juan.cuzmar.s@gmail.com> - 1.14-1.m264
- Initial packaging Initial packaging for Maqui Linux instructions.
