# Maqui Linux release signing policy

## Scope

This policy records the final user decisions of 2026-11-13/14 for D3 in
`odd/tasks/cli-mvp.md`: release signing ownership, fingerprints, rotation,
revocation and transition, including the dedicated automation subkey approved
on 2026-12-13.

No agent, CI job or script may create, unlock or export release key material unattended.
Only the user runs the ceremony or handles a passphrase. The automation
signing subkey is the one exception for signing: `scripts/batch-sign-rpms.sh`
uses it unattended from its dedicated keyring. Tests use throwaway keys only.

## Keys and fingerprints

Release key identity: `Maqui Linux Release <release@maquilinux.org>`.

| Key | Full public fingerprint | Algorithm | Usage | Expiry |
|-----|-------------------------|-----------|-------|--------|
| Primary | `6CB659CAC733F22436B81DB25C5012D739130755` | RSA 4096 | Certify only | No expiry |
| Signing subkey | `BB48C18B6EC88389933F17A2EE26817981F8024A` | RSA 4096 | Signing | 2028-11-13 |
| Automation signing subkey | Recorded after the ceremony | RSA 4096 | Signing, unattended | One year, renewed by the user |

The primary stays **OFFLINE** and is used only to certify subkeys. An offline
backup is kept on a separate disk, with its revocation certificate next to it.
The published primary fingerprint never changes; routine rotation replaces
the signing subkey, not the primary trust anchor.

## Custody

This is the amendment to runner decision 10: until the user has another
machine, signing runs on `rog` in the dedicated keyring
`GNUPGHOME=~/.gnupg-maqui-release`, apart from personal keys. That keyring
holds only the signing subkey; strip-primary is complete. The gpg-agent cache
is 60 s default and 300 s maximum. The passphrase is typed only by the user.

The automation keyring on `rog`, `~/.gnupg-maqui-autosign`, holds only the
dedicated subkey and no passphrase. It is not the manual or default GnuPG
keyring. Use `MQL_SIGN_UNATTENDED=1` only with an explicit `MQL_SIGN_REPO`,
this `MQL_SIGN_GNUPGHOME`, and the printed `MQL_SIGN_FINGERPRINT`.

Signing stays off the build runner (the builder role). `rog` also holds
publishing credentials as the publisher role. These roles are distinct even
while signer and publisher share this machine.

Known risk: `rog` also runs the swarm and agent sessions as the same user.
The swarm sandbox refuses to mount `~/.gnupg`, but processes outside the
sandbox are not confined. A dedicated keyring does not remove this same-user
risk. Signing moves to a separate machine when one exists.

## Fingerprint publication

Publish the primary fingerprint on the verification page of maquilinux.org
and in the shipped maquilinux-release package. Compare the full fingerprint,
not only a short key ID. repo.maquilinux.org is the only repository endpoint.
Publication of the new public key follows the re-signing order below.

## Rotation

Rotate the signing subkey 6 months before expiry, around 2028-05 (May 2028).
The user runs the ceremony and types the passphrase; the offline primary
certifies the new subkey. Old and new signing subkeys overlap until the old
one expires on 2028-11-13.

For the automation subkey, mount the offline disk and run this command yourself:

```sh
scripts/release-key-ceremony.sh add-autosign-subkey /run/media/stuff/maqui-release-offline
```

Type the primary passphrase only in pinentry. When prompted, set the new
subkey's passphrase to blank in the automation keyring. The command checks
that the new subkey signs after clearing the agent cache, keeps a new
date-stamped offline backup, and prints the signing fingerprint. For
rotation, set `MAQUI_AUTOSIGN_GNUPGHOME` to a new, unused path. The ceremony
restores the latest dated backup, never replaces the previous keyring or
backups, and refuses a second backup on the same UTC date.

To keep the rotation date from being missed, the repository signature verifier
must warn when fewer than 210 days remain before the signing subkey expires.
This warning is a requirement for a separate, later verifier item; this
document does not implement it. The warning must leave time for the user-run
six-month rotation ceremony, not replace it with automated key handling.

## Revocation

Keep the revocation certificate with the offline primary backup on its separate
disk. The user uses that certificate if the primary is compromised or lost.
If a signing subkey is compromised, the primary revokes that subkey and
certifies its replacement in a user-run ceremony. Revocation is an emergency
response, distinct from routine rotation and its overlap period.

Revocation of legacy keys remains OPEN; retaining them during transition does
not authorize their revocation now.

## Legacy keys

maquilinux-release keeps **both legacy public keys** next to the new release
key so existing installations keep verifying during the transition:

- `D8B34636E6A25C8C`: shipped today in `SOURCES/RPM-GPG-KEY-maquilinux`;
  signs 31 published RPMs.
- `F2008A80753F302A`: identity `security@maqui-linux.org`;
  signs 138 published RPMs.

`F073E9165315F765` (`packages@glats.org`) is not the official release key.
The decision to revoke the old keys is separate and remains OPEN.

## Re-signing order

Snapshot as of 2026-11-14: the repository has 269 RPMs, of which 138 are signed
with `F2008A80753F302A`, 31 with `D8B34636E6A25C8C`, and 100 are unsigned.
`SOURCES/maquilinux.repo` sets `gpgcheck=1`.

Re-signing belongs to the user, including this mandatory order:

1. Re-sign the repository RPMs.
2. Then publish the new public key on repo.maquilinux.org and ship it in
   maquilinux-release, retaining both legacy public keys.

The reverse order would publish a key that does not verify the published
packages. This document neither performs these operations nor changes any
key file, package spec or signing script.

## Open decisions

- **OPEN:** whether and when to revoke the legacy keys `D8B34636E6A25C8C`
  and `F2008A80753F302A`; this requires a later, separate user decision.
- The replacement signing machine and migration date are not yet specified;
  moving signing off `rog` when another machine exists is already decided.
- Any operational details not fixed above require a separate user decision;
  this policy does not invent them or authorize agents to act on key material.
