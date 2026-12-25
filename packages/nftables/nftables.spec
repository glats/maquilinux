%global debug_package %{nil}

Name:           nftables
Version:        1.1.7
Release:        2.m264%{?dist}
Summary:        Netfilter nftables high level userspace API library and tools
License:        GPL-2.0-or-later
URL:            https://netfilter.org/projects/nftables/
Source0:        https://netfilter.org/projects/nftables/files/nftables-%{version}.tar.bz2
Source1:        nftables.initd

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  libmnl-devel
BuildRequires:  libnftnl-devel
BuildRequires:  libxtables-devel
BuildRequires:  maquilinux-macros
Requires:       libmnl
Requires:       libnftnl
Requires:       libxtables
Requires:       maquilinux-macros

%description
nftables is the Netfilter project's packet filtering framework. It provides
the nft command-line tool and the libnftables library for managing
packet filtering rules.

%prep
%autosetup -n nftables-%{version}

%build
%if "%{_target_cpu}" == "i686"
mkdir -p build32
cd build32
CC="gcc -m32" CXX="g++ -m32" \
../configure \
    --prefix=%{_prefix} \
    --sysconfdir=/etc \
    --libdir=/usr/lib/i386-linux-gnu \
    --disable-static \
    --disable-python \
    --with-cli=readline
make %{?_smp_mflags}
cd ..
%else
mkdir -p build
cd build
../configure \
    --prefix=%{_prefix} \
    --sysconfdir=/etc \
    --libdir=/usr/lib/x86_64-linux-gnu \
    --disable-static \
    --disable-python \
    --with-cli=readline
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

# Install init script (but service is DISABLED by default)
install -D -m 0755 %{SOURCE1} %{buildroot}/etc/init.d/nftables

# Remove systemd units
rm -rf %{buildroot}/usr/lib/systemd

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | awk '
    $0 == "/etc/init.d/nftables" { print; next }
    $0 ~ "^/etc/"            { print "%%config(noreplace) " $0; next }
                             { print }
' > %{_builddir}/nftables-files.list

%preun
%maqui_service_disable nftables

%files -f %{_builddir}/nftables-files.list
%defattr(-,root,root,-)

%changelog
* Thu Dec 24 2026 Maqui Linux <info@maquilinux.org> - %{version}-2.m264
- Pass only the service name to the service-disable macro. The extra argument was consumed as the macro's own name, so erasing the package never removed its runlevel link.

* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.1.7-1.m264
- Initial Maqui Linux release with m264 tag
- Service installed but DISABLED by default