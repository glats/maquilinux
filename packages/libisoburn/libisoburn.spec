%global source0_sha256 2b80a6f73dd633a5d243facbe97a15e5c9a07644a5e1a242c219b9375a45f71b
%global __requires_exclude ^/usr/bin/wish$
# SPECS/libisoburn.spec
# Library to create, modify, and burn ISO 9660 images (xorriso)

Summary:        Library for creating ISO 9660 images
Name:           libisoburn
Version:        1.5.6
Release:        4.m264%{?dist}
License:        GPLv2+
Group:          System/Base
URL:            https://dev.lovelyhq.com/libburnia/libisoburn
Source0:        https://files.libburnia-project.org/releases/libisoburn-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  libburn >= 1.5.6
BuildRequires:  libisofs >= 1.5.6
# readline and zlib headers present from LFS build

Requires:       libburn >= 1.5.6
Requires:       libisofs >= 1.5.6

%global debug_package %{nil}

%description
libisoburn is a library to create, modify, and burn ISO 9660 images.
It includes the xorriso command line tool, which can:
- Create ISO images from files and directories
- Extract files from ISO images
- Modify existing ISO images
- Copy ISO images to CD, DVD, or BD
- Provide a frontend to mkisofs and cdrecord

xorriso is used to create bootable ISO images for Maqui Linux releases.

%prep
echo "%{source0_sha256}  %{SOURCE0}" | sha256sum -c -
%setup -q

%build
./configure \
    --prefix=/usr \
    --libdir=/usr/lib/x86_64-linux-gnu \
    --enable-xattr \
    --enable-acl \
    --enable-libz \
    --enable-libreadline

make %{?_smp_mflags}

%install
make install DESTDIR=%{buildroot}

# Remove libtool archives and static lib
find %{buildroot} -name '*.la' -delete
find %{buildroot} -name '*.a' -delete
# Remove info dir file (managed by install-info)
rm -f %{buildroot}/usr/share/info/dir

# Create symlink for mkisofs compatibility
ln -s xorrisofs %{buildroot}/usr/bin/mkisofs

%files
%license COPYING COPYRIGHT
%doc README
/usr/bin/xorriso
/usr/bin/xorrisofs
/usr/bin/xorrecord
/usr/bin/xorriso-dd-target
/usr/bin/xorriso-tcltk
/usr/bin/osirrox
/usr/bin/mkisofs
/usr/include/libisoburn/
/usr/lib/x86_64-linux-gnu/libisoburn.so*
/usr/lib/x86_64-linux-gnu/pkgconfig/libisoburn-1.pc
/usr/share/man/man1/xorriso.1*
/usr/share/man/man1/xorrisofs.1*
/usr/share/man/man1/xorrecord.1*
/usr/share/man/man1/xorriso-dd-target.1*
/usr/share/man/man1/xorriso-tcltk.1*
/usr/share/info/xorriso*.info*
/usr/share/info/xorrecord.info*

%post
/sbin/ldconfig

%postun
/sbin/ldconfig

%changelog
* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - %{version}-4.m264
- Do not require wish for the optional xorriso-tcltk front end

* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - %{version}-3.m264
- Rebuild signed by the pinned release key; pin the source checksum

* Wed Nov 11 2026 Maqui Linux <info@maquilinux.org> - 1.5.6-1.m264
- Add the .m264 distribution tag to Release (T19); no payload change.

* Mon Mar 24 2025 Maqui Linux Team <team@maqui-linux.org> - 1.5.6-1
- Initial package for Maqui Linux
- Includes xorriso for ISO creation
- mkisofs symlink for compatibility
