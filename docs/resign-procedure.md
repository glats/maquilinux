# Re-signing procedure

## Scope

This is the ordered procedure the maintainer follows to re-sign the published
repository RPMs with the release signing subkey and then publish the release
package and the public key. The user runs it: it needs the passphrase, the
signing subkey and publishing access. No agent, CI job or script creates,
unlocks, exports or uses key material or handles the passphrase, as
`docs/signing-policy.md` states. Fingerprints, custody and the reason for the
order come from that policy; this document adds the commands, the evidence
and the rollback.

Tools: `scripts/release-key-ceremony.sh` (key custody, user-run),
`scripts/verify-repo-signatures.sh` (read-only audit) and
`scripts/batch-sign-rpms.sh` (re-signing with `--dry-run`).

## Prerequisites

Signer config, runner-local in `mql.local` or exported:

```
export MQL_SIGN_FINGERPRINT=BB48C18B6EC88389933F17A2EE26817981F8024A
export MQL_SIGN_GNUPGHOME=~/.gnupg-maqui-release
```

`MQL_SIGN_FINGERPRINT` is the full fingerprint of the signing subkey, never
the primary and never a short key ID. The source is the publisher target
(`MQL_PUBLISHER_HOST`, `MQL_REPO_SYNC_PATH`, `MQL_RELEASEVER`) or
`MQL_SIGN_REPO` (`[host:]path` of the release tree). `MQL_SIGN_STAGING`
optionally names the pull directory. Keep one evidence directory for the run,
for example `~/resign-evidence-<date>`, and write each step's output there
with `tee`. Run steps 5 and 6 for every architecture of the release
(`x86_64`, `i686`).

## Procedure

Stop at the first step that fails. Do not continue past a non-zero exit.

### 1. Confirm the signing keyring

Run `scripts/release-key-ceremony.sh status` on rog. It must report that the
host holds only the signing subkey. If it reports the primary secret key, run
`scripts/release-key-ceremony.sh strip-primary` first and type the passphrase.
Evidence: `01-key-status.txt`, the `status` output.

### 2. Audit the repository before

Run `scripts/verify-repo-signatures.sh <release-tree>/x86_64/stable` on the
host that holds the tree, or on a read-only `rsync -a` copy of it. It prints
the signing key ID of every RPM and a summary by key. Expected today: RPMs
signed by `F2008A80753F302A` and `D8B34636E6A25C8C` and unsigned ones, which
is why the exit status is 1. Evidence: `02-audit-before.txt`.

### 3. Back up the channel

Copy the whole release tree to a dated sibling directory on the publisher
(`rsync -a <release-tree>/ <release-tree>.pre-resign-<date>/`). Nothing in the
procedure deletes it. Evidence: `03-backup.txt`, the path and
`rsync --dry-run --checksum` showing no difference.

### 4. Dry run

Run `scripts/batch-sign-rpms.sh --dry-run --channel testing` and again with
`--channel stable`. Each prints the target fingerprint, every RPM it would
sign with its current signer, and the count. It calls neither gpg nor rpmsign
and changes no file. Every RPM not already signed by the target key is
listed, including those signed by `D8B34636E6A25C8C`, so the final audit
shows one key. Review the list and refuse to go on if it holds a corrupt RPM
or an unexpected count. Evidence: `04-dry-run-testing.txt`,
`04-dry-run-stable.txt`.

### 5. Re-sign testing, then stable

Run `scripts/batch-sign-rpms.sh --channel testing`, then
`scripts/batch-sign-rpms.sh --channel stable`. The script checks that the
subkey is present, unexpired and signing-capable, pulls the RPMs into staging,
signs with the subkey, verifies the staged RPMs against the fingerprint and
only then pushes them back. The passphrase is typed in pinentry. A failure
leaves the staged RPMs in place and pushes nothing; re-running resumes,
because RPMs already signed by the target are skipped. Evidence:
`05-sign-testing.txt`, `05-sign-stable.txt`.

### 6. Verify against the new fingerprint

Run `scripts/verify-repo-signatures.sh --expect BB48C18B6EC88389933F17A2EE26817981F8024A <release-tree>/x86_64/stable`
for every channel and architecture. It must exit 0: no UNSIGNED, no
CORRUPT, no UNEXPECTED signer. Evidence: `06-audit-after.txt`.

### 7. Refresh the repository metadata

Run `createrepo_c --update <release-tree>/x86_64/stable` (and the testing
directory and `i686`) on the publisher. Evidence: `07-createrepo.txt`.

### 8. Publish the release package and the public key last

Only after step 7 succeeds:

1. Build `packages/maquilinux-release/maquilinux-release.spec` once the three key files of
   `docs/key-migration.md` are in `packages/maquilinux-release/sources/`, put the RPM in the testing
   directory, run step 5 and step 6 again, and run step 7 so it is signed
   with the new key like every other RPM.
2. Publish `packages/maquilinux-release/sources/RPM-GPG-KEY-maquilinux` at the root of
   the repository on repo.maquilinux.org, next to the release directories.
3. Publish the fingerprint on the verification page of maquilinux.org.

The reverse order would publish a key that does not verify the published
packages. Evidence: `08-publish.txt`, the URLs and `sha256sum` of what was
published.

## Effect on existing installs

Existing installs trust only the key shipped before this change. Once the
RPMs are signed with the new key, those installs reject them until they trust
that key. `docs/key-migration.md` describes how they get it.

## Rollback

Before step 8 nothing reached clients: restore the affected channel from the
backup of step 3 with `rsync -a --checksum <backup>/<arch>/<channel>/
<release-tree>/<arch>/<channel>/`, run `createrepo_c --update` and audit with
step 2. Move a failed tree aside instead of deleting it. After step 8, put
the previous `maquilinux-release` back in the channel, restore the metadata
the same way and take the public key file off the repository root. Rolling
back re-signing does not revoke any key; revocation follows
`docs/signing-policy.md`.

## Evidence manifests and promotion

Re-signing rewrites the RPM header, so every RPM changes bytes. Evidence
manifests from `scripts/evidence-manifest.sh` and the byte checks of
`scripts/promote.sh` no longer match re-signed files, and the same RPM signed
separately in testing and in stable differs between the two channels, which
`scripts/promote.sh` refuses. This is an open decision for the user:

- (a) Re-qualify after re-signing before promoting to stable (recommended:
  honest, slower).
- (b) Extend the manifest with a signature-only rebind that proves identical
  payload digests (needs its own item).
- (c) Re-sign only before the first promotion of 26.4.

Until it is decided, do not run `scripts/promote.sh` over re-signed files.
