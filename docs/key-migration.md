# Release key migration for users

## Who this is for

You run a Maqui Linux install, image or build chroot and `dnf` reports a
signature or key problem after the repository was re-signed with the new
release key, or you want to check which keys your system trusts. The
maintainer-side steps are in `docs/resign-procedure.md`; key custody, rotation
and revocation are in `docs/signing-policy.md`.

## The keys

| Key | Identifier | Role |
|-----|------------|------|
| Release primary | `6CB659CAC733F22436B81DB25C5012D739130755` | published trust anchor, never changes |
| Release signing subkey | `BB48C18B6EC88389933F17A2EE26817981F8024A` | signs the repository RPMs |
| Legacy key | `D8B34636E6A25C8C` | signed the earlier packages; shipped before |
| Legacy key | `F2008A80753F302A` | signed earlier packages; never shipped before |

`maquilinux-release` installs all three public key files in
`/etc/pki/rpm-gpg` and lists all three in `gpgkey=` of
`/etc/yum.repos.d/maquilinux.repo` (source:
`packages/maquilinux-release/sources/maquilinux.repo`), so packages signed by any of them keep
verifying. Compare the full 40-hex fingerprint, never only a short key ID.
The fingerprint is published on the verification page of maquilinux.org and
in this document; both must match what you import.

## Existing installs

Existing installs trust only the key that was shipped before this change, so
they reject packages signed with the new key until they trust it. There are
two ways.

**Upgrade `maquilinux-release`.** `dnf upgrade maquilinux-release` installs
the three key files, imports them in `%post` and updates the repository file.
This only works unattended if the release package itself is signed with a key
the install already trusts. Whether the release package gets an additional
signature by the old key `D8B34636E6A25C8C` for this one upgrade is an open
decision (see below). Without it, use the manual import.

**Manual import, always possible.** As root, with the key file published next
to the release directories on repo.maquilinux.org:

```
curl -fsSLO https://repo.maquilinux.org/linux/maquilinux/RPM-GPG-KEY-maquilinux
gpg --show-keys --with-fingerprint RPM-GPG-KEY-maquilinux
```

Check that the printed primary fingerprint is exactly
`6CB659CAC733F22436B81DB25C5012D739130755`, and that it equals the one on the
maquilinux.org verification page. Only then:

```
rpm --import RPM-GPG-KEY-maquilinux
dnf upgrade maquilinux-release
rpm -qa 'gpg-pubkey*'
```

The last command lists the imported keys; one of them names
`Maqui Linux Release <release@maquilinux.org>`. If the fingerprint differs,
stop and do not import the file.

## Fresh installs and images

A fresh install gets `maquilinux-release` from the repository as part of the
base package set, so it trusts all three keys from the first transaction; the
installer image is composed from that package set. Composing an image reads
every `RPM-GPG-KEY-*` file in the build chroot (`lib/iso.sh`), so the build
chroot must have the new `maquilinux-release` installed before it composes
from re-signed packages: run `dnf upgrade maquilinux-release` in the chroot
(`mql chroot --exec "dnf upgrade maquilinux-release"`).

## Retiring the legacy keys

Retiring a legacy key is a later, separate decision of the maintainer;
keeping the keys now does not authorize revoking them. When the maintainer
decides it, the order is: a `maquilinux-release` release that no longer ships
the legacy key files and drops them from `gpgkey=`; every supported install
upgrading to it; only then, on each system, removing the legacy key from the
RPM database (`rpm -e` of its `gpg-pubkey` entry from `rpm -qa 'gpg-pubkey*'`).
Revocation of a legacy key follows `docs/signing-policy.md`.

## Open decisions

- **OPEN:** whether the one release package that carries the new key is
  additionally signed with the old key `D8B34636E6A25C8C`, for a smooth
  upgrade. It needs that secret key to still exist and the user to hold it.
  The recommendation is to do it if the key is available, and otherwise to
  require the manual import above.
- **OPEN:** when to retire and revoke the legacy keys `D8B34636E6A25C8C` and
  `F2008A80753F302A`.
- The exact location of the published public key file is confirmed when the
  maintainer publishes it (step 8 of `docs/resign-procedure.md`).
