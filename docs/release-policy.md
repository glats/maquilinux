# Maqui Linux release policy

## Scope

This policy records the final user decisions of 2026-11-13/14 for Maqui Linux
release cadence, version names, support, security response and end of life
(EOL). It is documentation only: it does not schedule releases, promote
packages or change signing or publication tooling. Execution belongs to
Beads; scope and evidence remain in `odd/roadmap.md` (EP03/EP07 and F05,
trusted-release-lifecycle).

## Source text

The following sentences are quoted verbatim from `Distro.md`, including its
historical codename and wording.

Section 1.2, Releases & Support:

> Ideally, there should be two types of release points in pulsar.

Section 1.2.1, Biannual:

> Two release points per year, if possible, at specific points in time

Section 1.2.2, Long Time Support (LTS):

> The Long Time Support (LTS for the rest of this document) should have a period of two years span.

Section 1.3, Development:

> There should be a rolling development repository which is constantly updated with updates for packages and custom software built in house to support the distribution. When the time for a new release arrives, this rolling repo will be copied as a snapshot, then frozen except for bug fixes and security patches until it is released.

## Cadence and version names

The goal is two release points per year, **if possible**, as section 1.2.1
states. No particular release dates are fixed here. Development rolls in
the development repository; before a release, a snapshot is frozen, allowing
only bug fixes and security patches until release (section 1.3).

Official release names follow **YY.MM**, for example `26.4`. The historical
major/minor ISO numbering is superseded as explained below.

## Support window

An LTS release has a support window of two years from its release, following
section 1.2.2. The date or version of the first LTS remains OPEN.

The non-LTS support length is OPEN: section 1.2 does not specify it. This
policy neither assigns a duration nor treats the next release point as a
confirmed support cutoff.

Maintaining two supported branches in parallel (LTS plus current) is a heavy
load for one part-time maintainer, as the user recorded. The source's
"if possible" qualification matters; the cadence is not an unconditional
delivery promise.

## Security response

The snapshot freeze permits security patches as well as bug fixes, per
section 1.3. This does not establish a security-response process or service
level. Who triages reports, the disclosure contact and target response times
remain OPEN; no contact or response deadline is invented here.

Packages use the existing tested-byte promotion mechanism in
`docs/promotion.md`. Key custody, rotation and revocation follow
`docs/signing-policy.md`; this policy grants no new signing authority.

## End of life

An LTS release reaches EOL two years after its release. Non-LTS EOL depends
on the still-open support-length decision; no cutoff is set here.

At EOL, no more packages are promoted to that release's stable channel,
using the channel and promotion model in `docs/promotion.md`. The signing
key lifecycle remains governed by `docs/signing-policy.md`; release EOL
does not itself authorize a new key operation. Archive retention and
announcement channels remain OPEN rather than introducing new mechanisms.

## Conflicts with Distro.md

Section 1.17, "Distribution Versioning", describes numerical major/minor
ISO names such as 15, 15.1 and 16. That conflicts with the official YY.MM
release names. YY.MM wins under the official scope and the user's final
decisions; section 1.17 is superseded, not a second naming policy.
`odd/roadmap.md` already records the section as historical in its
`Distro.md:228-242` row. This policy does not edit `Distro.md`.

## Open decisions

1. **OPEN: non-LTS support length**, and consequently its EOL cutoff.
2. **OPEN: first LTS** release date or version.
3. **OPEN: security-response process**: who triages, the disclosure contact,
   and target response times.
4. **OPEN: archive retention** after EOL.
5. **OPEN: announcement channels** for releases and EOL.
