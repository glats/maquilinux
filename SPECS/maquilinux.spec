Summary: Maqui Linux base configuration
Name: maquilinux
Version: 2
Release: 4.m264%{?dist}
License: BSD-3-Clause
Group: Maquilinux/Base
URL: https://maquilinux.org
BuildArch: noarch
Source0: maquilinux.repo

# Directory layout is now owned by filesystem.spec
Requires: filesystem
Requires:       maquilinux-release

# Built inside a minimal Maqui Linux chroot without find-debuginfo or brp helpers.
# Disable automatic debuginfo and BRP post scripts for consistent packaging.
%global debug_package %{nil}
%global _enable_debug_packages 0
%global __debug_install_post %{nil}
%global __os_install_post %{nil}

%description
Maqui Linux is an independent Linux distribution built from source,
managed with RPM and DNF5. This package provides the base system
configuration files (passwd, group, network config, os-release,
DNF repository setup) and log file seeds. Directory layout ownership
was moved to the filesystem package in version 2.

%prep
%build
%install

# Create only the directories this package needs for its config files
install -vdm 755 %{buildroot}/etc
install -vdm 755 %{buildroot}/etc/ld.so.conf.d
install -vdm 755 %{buildroot}/etc/yum.repos.d
install -vdm 755 %{buildroot}/etc/dnf/vars
install -vdm 755 %{buildroot}/var/log

cat > %{buildroot}/etc/passwd <<- EOF
root:x:0:0:root:/root:/bin/bash
bin:x:1:1:bin:/dev/null:/usr/bin/false
daemon:x:6:6:Daemon User:/dev/null:/usr/bin/false
dhcpcd:x:85:85:dhcpcd privilege separation:/var/lib/dhcpcd:/usr/sbin/nologin
messagebus:x:18:18:D-Bus Message Daemon User:/run/dbus:/usr/bin/false
uuidd:x:80:80:UUID Generation Daemon User:/dev/null:/usr/bin/false
nobody:x:65534:65534:Unprivileged User:/dev/null:/usr/bin/false
EOF

cat > %{buildroot}/etc/shadow <<- EOF
root:*:20800:0:99999:7:::
bin:*:20800::::::
daemon:*:20800::::::
dhcpcd:*:20800::::::
messagebus:*:20800::::::
uuidd:*:20800::::::
nobody:*:20800::::::
EOF

cat > %{buildroot}/etc/group <<- EOF
root:x:0:
bin:x:1:daemon
sys:x:2:
kmem:x:3:
tape:x:4:
tty:x:5:
daemon:x:6:
dhcpcd:x:85:
floppy:x:7:
disk:x:8:
lp:x:9:
uucp:x:14:
dialout:x:10:
audio:x:11:
video:x:12:
utmp:x:13:
cdrom:x:15:
adm:x:16:
messagebus:x:18:
input:x:24:
mail:x:34:
kvm:x:61:
uuidd:x:80:
wheel:x:97:
users:x:999:
nogroup:x:65534:
EOF

cat > %{buildroot}/etc/ld.so.conf <<- EOF
include /etc/ld.so.conf.d/*.conf
/usr/local/lib
/usr/lib
/opt/lib
EOF

cat > %{buildroot}/etc/nsswitch.conf <<- EOF
passwd: files
group: files
shadow: files

hosts: files dns
networks: files

protocols: files
services: files
ethers: files
rpc: files
EOF

cat > %{buildroot}/etc/hosts <<- EOF
127.0.0.1  localhost
::1        localhost
EOF

cat > %{buildroot}/etc/hostname <<- EOF
maquilinux
EOF

cat > %{buildroot}/etc/shells <<- EOF
/bin/sh
/bin/bash
/usr/bin/sh
/usr/bin/bash
EOF

cat > %{buildroot}/etc/profile <<- 'EOF'
# /etc/profile: system-wide shell initialisation for login shells.

umask 022

export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

if [ -d /etc/profile.d ]; then
    for _maqui_profile in /etc/profile.d/*.sh; do
        [ -r "$_maqui_profile" ] && . "$_maqui_profile"
    done
    unset _maqui_profile
fi

if [ -n "${BASH_VERSION-}" ] && [ -z "${PS1-}" ]; then
    PS1='\u@\h:\w\$ '
fi
EOF


cat > %{buildroot}/etc/fstab <<- EOF
# <file system> <dir> <type> <options> <dump> <pass>
# /dev/sda1      /     ext4   defaults  1      1
EOF

cat > %{buildroot}/etc/os-release <<- EOF
NAME="Maqui Linux"
VERSION="26.4"
ID=maquilinux
VERSION_ID=26.4
PRETTY_NAME="Maqui Linux 26.4"
HOME_URL="https://maquilinux.org/"
EOF

# DNF/YUM repository configuration
# DNF releasever variable (ensures $releasever resolves correctly)
echo "26.4" > %{buildroot}/etc/dnf/vars/releasever

# Create log file seeds
touch %{buildroot}/var/log/{btmp,lastlog,faillog,wtmp}
chgrp -v 13 %{buildroot}/var/log/lastlog
chmod -v 664 %{buildroot}/var/log/lastlog
chmod -v 600 %{buildroot}/var/log/btmp

%files
%defattr(-,root,root)

# Log files with special permissions
%attr(600,root,root) /var/log/btmp
%attr(664,root,utmp) /var/log/lastlog
%attr(664,root,utmp) /var/log/wtmp
%config(noreplace) %attr(664,root,root) /var/log/faillog

# System configuration files
%attr(664,root,root) /etc/ld.so.conf
%attr(664,root,root) /etc/nsswitch.conf
%config(noreplace) /etc/passwd
%config(noreplace) /etc/group
%config(noreplace) %attr(0600,root,root) %verify(not md5 size mtime) /etc/shadow
%config(noreplace) /etc/hosts
%config(noreplace) /etc/hostname
%config(noreplace) /etc/shells
%config(noreplace) /etc/profile
# /etc/resolv.conf now owned by maquilinux-release
%config(noreplace) /etc/fstab
%config(noreplace) /etc/os-release
# /etc/yum.repos.d/maquilinux.repo now owned by maquilinux-release
%config(noreplace) /etc/dnf/vars/releasever

%changelog
* Thu Dec 24 2026 Maqui Linux <info@maquilinux.org> - 2-4.m264
- Ship /etc/shells so pkexec can validate the caller's shell; without it pkexec exited 127 and the installer launcher did nothing.
- Ship /etc/profile so login shells get a PATH and the /etc/profile.d fragments; no package provided it.

* Wed Dec 23 2026 Maqui Linux <info@maquilinux.org> - 2-3.m264
- Seed the uucp group and the dhcpcd account, which dhcpcd and OpenRC expect and which the dhcpcd package installs before this package does.

* Mon Dec 14 2026 Maqui Linux <info@maquilinux.org> - 2-2.m264
- Ship /etc/shadow with a locked entry for every account in passwd. Without a root entry pam_unix could not retrieve the account and the live console autologin failed.
- Default /etc/hostname to maquilinux: its first line was a comment, which the OpenRC hostname service would have applied as the hostname.

* Mon May 04 2026 Maqui Linux <info@maquilinux.org> - 2-1.m264
- Version 2: directory ownership transferred to filesystem.spec.
- Now owns only config files (passwd, group, os-release, etc.) and log seeds.
- Added Requires: filesystem for directory layout.
* Tue Dec 23 2025 Juan Cuzmar <juan.cuzmar.s@gmail.com> - 1-1.m264
- Maquilinux base package and filesystem layout.
