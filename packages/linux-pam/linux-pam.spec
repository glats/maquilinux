%global debug_package %{nil}

Name:           linux-pam
Version:        1.7.4
Release:        3.m264%{?dist}
Summary:        Pluggable Authentication Modules for Linux
License:        BSD-3-Clause
URL:            https://github.com/linux-pam/linux-pam
Source0:        https://github.com/linux-pam/linux-pam/releases/download/v%{version}/Linux-PAM-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  meson
BuildRequires:  ninja
BuildRequires:  pkgconf
BuildRequires:  bison
BuildRequires:  flex
BuildRequires:  libxcrypt-devel
BuildRequires:  libcap-devel
Requires:       libxcrypt
Requires:       libcap
Provides:       linux-pam-devel = %{version}-%{release}

%description
Linux-PAM (Pluggable Authentication Modules for Linux) is a suite of
shared libraries that enable the local system administrator to choose how
applications authenticate users.

%prep
%autosetup -n Linux-PAM-%{version}

%build
%if "%{_target_cpu}" == "i686"
export CC="gcc -m32"
pam_libdir=/usr/lib/i386-linux-gnu
%else
pam_libdir=/usr/lib/x86_64-linux-gnu
%endif
meson setup build \
    --prefix=%{_prefix} \
    --sysconfdir=%{_sysconfdir} \
    --libdir="$pam_libdir" \
    --libexecdir="$pam_libdir/security" \
    --default-library=shared \
    -Daudit=disabled \
    -Dselinux=disabled \
    -Dnis=disabled \
    -Ddocs=disabled
meson compile -C build %{?_smp_mflags}

%install
rm -rf %{buildroot}
DESTDIR=%{buildroot} meson install -C build --no-rebuild

# PAM configuration files
install -d -m 0755 %{buildroot}/etc/pam.d
install -d -m 0755 %{buildroot}/etc/security

cat > %{buildroot}/etc/pam.d/system-auth << 'EOF'
auth        required      pam_env.so
auth        required      pam_faildelay.so delay=2000000
auth        sufficient    pam_unix.so nullok try_first_pass
auth        requisite     pam_succeed_if.so uid >= 1000 quiet_success
auth        required      pam_deny.so

account     required      pam_unix.so
account     sufficient    pam_localuser.so
account     sufficient    pam_succeed_if.so uid < 1000 quiet
account     required      pam_permit.so

password    sufficient    pam_unix.so sha512 shadow nullok try_first_pass
password    required      pam_deny.so

session     optional      pam_keyinit.so revoke
session     required      pam_limits.so
session     [success=1 default=ignore] pam_succeed_if.so service in crond quiet use_uid
session     required      pam_unix.so
EOF

cat > %{buildroot}/etc/pam.d/password-auth << 'EOF'
auth        required      pam_env.so
auth        required      pam_faildelay.so delay=2000000
auth        sufficient    pam_unix.so nullok try_first_pass
auth        requisite     pam_succeed_if.so uid >= 1000 quiet_success
auth        required      pam_deny.so

account     required      pam_unix.so
account     sufficient    pam_localuser.so
account     sufficient    pam_succeed_if.so uid < 1000 quiet
account     required      pam_permit.so

password    sufficient    pam_unix.so sha512 shadow nullok try_first_pass
password    required      pam_deny.so

session     optional      pam_keyinit.so revoke
session     required      pam_limits.so
session     [success=1 default=ignore] pam_succeed_if.so service in crond quiet use_uid
session     required      pam_unix.so
EOF

cat > %{buildroot}/etc/pam.d/su << 'EOF'
auth            sufficient    pam_rootok.so
auth            required      pam_wheel.so use_uid
auth            include       system-auth
account         include       system-auth
password        include       system-auth
session         include       system-auth
session         optional      pam_xauth.so
EOF

cat > %{buildroot}/etc/pam.d/sudo << 'EOF'
auth            include       system-auth
account         include       system-auth
password        include       system-auth
session         optional      pam_keyinit.so revoke
session         required      pam_limits.so
EOF

cat > %{buildroot}/etc/pam.d/login << 'EOF'
auth            required      pam_securetty.so
auth            requisite     pam_nologin.so
auth            include       system-auth
account         include       system-auth
password        include       system-auth
session         required      pam_loginuid.so
session         include       system-auth
session         optional      pam_keyinit.so force revoke
session         optional      pam_motd.so
session         optional      pam_mail.so standard
EOF

cat > %{buildroot}/etc/pam.d/sshd << 'EOF'
auth            include       password-auth
account         required      pam_nologin.so
account         include       password-auth
password        include       password-auth
session         required      pam_loginuid.so
session         include       password-auth
session         optional      pam_keyinit.so force revoke
EOF

cat > %{buildroot}/etc/security/limits.conf << 'EOF'
# /etc/security/limits.conf
#
#Each line describes a limit for a user in the form:
#
#<domain>        <type>  <item>  <value>
#
#Where:
#<domain> can be:
#        - a user name
#        - a group name, with @group syntax
#        - the wildcard *, for default entry
#        - the wildcard %, with %group syntax, for maxlogin limit
#        - the wildcard @, for maxlogin limit for a group
#
#<type> can have the two values:
#        - "soft" for enforcing the soft limits
#        - "hard" for enforcing hard limits
#
#<item> can be one of the following:
#        - core - limits the core file size (KB)
#        - data - max data size (KB)
#        - fsize - maximum filesize (KB)
#        - memlock - max locked-in-memory address space (KB)
#        - nofile - max number of open file descriptors
#        - rss - max resident set size (KB)
#        - stack - max stack size (KB)
#        - cpu - max CPU time (MIN)
#        - nproc - max number of processes
#        - as - address space limit (KB)
#        - maxlogins - max number of logins for this user
#        - maxsyslogins - max number of logins on the system
#        - priority - the priority to run user process with
#        - locks - max number of file locks the user can hold
#        - sigpending - max number of pending signals
#        - msgqueue - max memory used by POSIX message queues (bytes)
#        - nice - max nice priority allowed to raise to values: 0-19
#        - rtprio - max realtime priority
#        - chroot - change root to directory (Debian-specific)

#<domain>      <type>  <item>         <value>
*               soft    core            0
*               hard    rss             10000
@student        hard    nproc           20
@faculty        soft    nproc           20
@faculty        hard    nproc           50
ftp             hard    nproc           0
@student        -       maxlogins       4
EOF

cd %{buildroot}
find . \( -type f -o -type l \) -printf '/%%P\n' | LC_ALL=C sort | awk '
    $0 ~ "^/etc/pam.d/"      { print "%%config(noreplace) " $0; next }
    $0 ~ "^/etc/security/"   { print "%%config(noreplace) " $0; next }
    $0 == "/usr/sbin/unix_chkpwd" { print "%%attr(4755,root,root) " $0; next }
                             { print }
' > %{_builddir}/linux-pam-files.list

%files -f %{_builddir}/linux-pam-files.list
%defattr(-,root,root,-)

%changelog
* Mon Dec 14 2026 Maqui Linux <info@maquilinux.org> - 1.7.4-3.m264
- Mark unix_chkpwd setuid root in the file manifest: the unprivileged build left it 0755, so pam_unix could not read /etc/shadow for non-root callers.

* Mon Dec 14 2026 Maqui Linux <info@maquilinux.org> - 1.7.4-2.m264
- Drop pam_pwquality from the password stacks of system-auth and password-auth: no package ships the module, and a missing requisite module made passwd fail with a module-unknown error.
- Drop use_authtok from pam_unix there, since it needs an earlier module to supply the new password.

* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 1.7.4-1.m264
- Initial Maqui Linux release with m264 tag
- PAM configuration for system-auth, password-auth, su, sudo, login, sshd