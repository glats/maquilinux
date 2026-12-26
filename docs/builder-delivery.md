# Builder delivery

**PROPOSAL — for human decision, not an implemented deployment procedure.**
This extends the delivery non-goal in `docs/go-builder.md` and the role model
in `docs/runner-model.md`. It compares delivery of the tool itself with delivery
of the RPMs and images it produces. The two trust chains are not interchangeable.
Beads owns execution; the specification/evidence links are
`odd/tasks/distro-quality-stack.md` (T6/T12 promotion, T16 roles).

## Constraints

- **Fixed user decisions, 2026-11-13:** decisions 1 and 3 name the binary
  `maqui-build` during coexistence, then `mql` at cutover. Bash `mql` stays
  untouched until that hard switch. All bash implementation files are removed
  together only after parity tests are green, not subcommand by subcommand.
- **Toolchain (decisions 2/6):** Go 1.26 is the floor. go1.26.10 is available
  on the gate, rog and thinkcentre, but absent from the Maqui chroot. There is
  no Go spec in `packages/` yet. A host-built tool is not proof of distro
  self-hosting; RPM package builds still happen inside the overlay chroot.
- **Execution (decisions 7, 8, 12):** the builder runs directly on
  thinkcentre.lan, by hand, systemd or ssh. GitHub is not the build path and
  there is no self-hosted runner for now. Build privilege comes only through
  a narrow sudoers helper with a fixed command list, not unrestricted sudo.
- **2026-11-14 amendment to decision 10/question 1, verified by the user:**
  the signer is now rog, not the maintainer's own machine. Its keyring holds
  only the release signing subkey; strip-primary is complete. The certify-only
  primary is backed up offline. Signing remains manual at each promotion;
  the release identity is @maquilinux.org. No release secret goes to the build
  host. No key material or fingerprints belong in this proposal.
- **Publisher (decision 11, amended for signer co-location):** rog receives
  signed RPMs into its publisher staging area and promotes testing to stable
  with evidence. The publisher role holds publishing credentials only; the
  signer role holds the signing subkey. These roles now share a host, not a
  credential store. Separate accounts and permissions are proposed below;
  this is not isolation against compromise of rog itself.
- **Hosting (questions 2/3):** nginx on rog serves
  repo.maquilinux.org/<YY.MM>/<basearch>/{testing,stable} and
  download.maquilinux.org. The legacy repository and download names keep serving during
  transition. OCI images go to GHCR under the user's organization; that push
  does not make GitHub a prerequisite for building.
- **Roles, not machines:** role assignment and endpoints come from runner-local
  configuration, never versioned configuration. `mql.conf` supplies project
  defaults, not machine assignments. The host names here explain the approved
  topology; evidence fields contain roles only (`docs/evidence-manifest.md`).

These decisions and the signing amendment supersede conflicting undecided
choices in the older proposals. Nothing here reopens naming, coexistence,
the Go floor, runner choice or signer location.

## Delivery options

All options deliver the same versioned tool, not its release credentials.
Static Go still needs external tools such as rpmbuild, gpg, createrepo_c and
the mount/chroot helpers for the relevant role (`docs/go-builder.md`).

### (a) Build from a tagged, signed git checkout on each host

Verify the signed tag using a locally trusted tool-source verification key,
resolve it to an immutable commit, then run go build with pinned Go, flags
and target. Do not build a moving branch. Record source revision, toolchain,
target and resulting binary checksum locally.

- **Cost:** low distribution setup, but repeat compilation and verification
  on every host and upgrade. Pin go1.26.10 initially, with `CGO_ENABLED=0`
  and trimpath; no unrecorded timestamps or host-specific build flags.
- **Risk:** more toolchains and source execution on credential-bearing hosts;
  a signed tag authenticates source, not the resulting executable. A local
  checksum detects later changes, but does not independently authenticate a
  compiler's output.
- **Builder needs:** Go, git, tag verification, trusted source and build inputs.
  **Signer needs:** the same compiler/source environment on rog, outside its
  signing account. **Publisher needs:** the same on rog, outside its publishing
  account. Co-location can share verified bytes, not secret account access.
  Compilation must never run with signing or publishing credentials.

### (b) Signed release artifact, produced once and copied to hosts

Produce a static `CGO_ENABLED=0` binary once per target from a verified signed
tag on thinkcentre.lan. Package the binary with a checksum file, detached
signature of that file, revision, exact toolchain, build flags and target.
Have the human review and sign the checksum file in the signer role; the
builder receives no private signing key. Copy the identical bundle to each
host through an authenticated transfer or removable media.

- **Cost:** moderate one-time artifact/signing and retention procedure; cheap
  per-host install, no compiler or Go runtime required on recipients.
- **Risk:** one compromised producer can affect all hosts. Signing is approval
  of bytes, not proof they are safe. Require test evidence and preferably a
  reproducibility comparison before approval. A checksum without an authenticated
  signature is insufficient; bootstrap the verification key independently.
- **Builder needs:** pinned Go and git to produce the bundle, plus signature
  verification before installing the approved result. **Signer needs:** the
  artifact verifier and the human-authorized tool-signing key, no Go required.
  **Publisher needs:** only the bundle and public verification key, no Go or
  private tool-signing key. On rog verify before either role executes the tool.

**Recommendation:** (b) initially, because rog can remain a consumer even
though Go is already installed there. Build tooling must not gain credentials
merely because the host has them.

### (c) A maquilinux-builder RPM after a golang spec and bootstrap

First add a reviewed golang spec in `packages/`, bootstrap its compiler from an
explicitly pinned, verified seed toolchain, then build and test Go in the
overlay chroot. Use that packaged compiler to build a maquilinux-builder RPM;
record seed provenance, compiler chain and RPM evidence. Until this chain
exists, use (a) or (b) rather than claim self-hosting.

- **Cost:** highest now: compiler packaging, bootstrap chain, architecture
  coverage, maintenance and another dependency cycle before tool delivery.
- **Risk:** circular bootstrap trust and target/host incompatibility. An RPM
  built for Maqui is not automatically installable on another host OS.
- **Builder needs:** the bootstrap inputs, chroot Go package and RPM tooling.
  **Signer needs:** RPM verification/signing tools and release subkey, not Go.
  **Publisher needs:** package verification and publication tools, not Go.
  Both roles on rog need a compatible RPM installation environment to consume
  the package; otherwise extract/deliver a separately verified artifact via (b).
  Installing it must not grant either role the builder's privileged helper.

## Per-role deployment

Use one approved release bundle per target, installed in immutable versioned
local directories with a local active-version pointer. Record each role's
version, source commit, target, checksum and trust-key identifier in local
deployment records; never record secrets in git. Pin an exact version and hash,
not latest. Prefer the same version across roles for each promotion; block an
unproven version/schema combination rather than silently mix versions.

| Role | Tool and pin | Credentials and privilege |
|------|--------------|---------------------------|
| builder, thinkcentre.lan | `maqui-build` approved version/hash; bash `mql` remains the production entry point until cutover | Narrow build helper; only scoped transfer access to staging if needed. No release key, nginx publication access or GHCR token. |
| signer, rog | Same approved `maqui-build` version/hash for future signing/evidence operations; existing signing tooling until cutover | Release signing subkey only, unlocked manually. Offline primary absent. No publisher credentials in the signer account. |
| publisher, rog | Same approved `maqui-build` version/hash for future promote/publish operations; bash tools until cutover | Scoped repository/download write access and GHCR push token; no signing-key access from the publisher account. |

For (b), each role verifies the checksum-file signature against its pre-trusted
public tool-verification key, then the binary checksum, target and pinned
version before activation. Recheck after transfer, and install with ownership
that prevents build jobs from replacing an active executable. For (a), verify
the tag and pinned source, build without secrets, then pin the local binary
checksum. For (c), verify the RPM signature with the trusted package key and
pin its exact version and payload digest; preserve bootstrap provenance.

**Which key signs the tool is still open.** A separate tool-signing key limits
trust coupling and can also authenticate source tags. Alternatively the release
signing subkey can sign the artifact checksum file, with explicit human
approval and documented tool-signing usage. The public release key is to be
published on maquilinux.org; a separate tool key would need its own authenticated
publication there. Fetching a key beside an artifact is not a trust bootstrap.
Neither option puts a secret on the builder. Never distribute the offline
primary with the tool. Separate signer/publisher accounts on rog reduce routine
credential exposure but cannot contain host administrator compromise.

## Promote and publish flow

This is the proposed end-to-end operator flow, not a claim that existing
scripts already implement the endpoint migration or account boundaries.

1. **Build on thinkcentre.lan:** pin the tool and source revisions, build RPMs
   in the overlay chroot and compose image candidates. Record build outputs
   with `scripts/evidence-manifest.sh`. Use role names, not hosts, in manifests.
   Transport candidates and provenance to the isolated signer staging area on
   rog; compare hashes after transfer. This replaces the original proposal's
   transfer to the maintainer's machine under the signing amendment.
2. **Manual sign on rog:** the maintainer reviews candidates in the signer
   role and signs with the release signing subkey. `scripts/batch-sign-rpms.sh`
   is an existing reference, not a safe implementation of this proposed flow:
   it uses a legacy identity/path, operates on stable and can suppress errors.
   Do not run it blindly for testing-to-stable delivery. Correct staging,
   identity selection and fail-closed signature verification need separate
   implementation work. The user must first re-sign the existing repository
   RPMs with the subkey, then replace the public key on repo.maquilinux.org and
   ship it in maquilinux-release, in that order. This proposal performs none of
   those operations.
3. **Handoff signed bytes to the publisher on rog:** transfer/copy from signer
   staging into publisher staging, with hashes and verified RPM signatures.
   This is a local cross-account handoff now, not a second build. Populate
   testing for exactly one release/basearch candidate set. Re-test the final
   signed RPM bytes and finalize a passing test-kind evidence manifest. RPM
   signing changes bytes: a manifest for unsigned RPMs cannot authorize them.
   If qualification runs elsewhere, transfer the signed set there and back
   unchanged and verify the returned evidence against the staged bytes.
4. **Promote testing to stable:** the publisher runs `scripts/promote.sh` with
   the release, architecture, repository root and exact manifest, as specified
   in `docs/promotion.md`. It requires a passing test manifest for exactly the
   candidate set, checks hashes/sizes and architecture, refuses conflicting
   stable bytes, copies and re-verifies the RPMs, stores the manifest and
   regenerates stable metadata. It does not sign, remotely publish or roll back.
   Missing/failed evidence or any byte mismatch stops the flow.
5. **Publish the repository:** publish the verified stable tree and metadata
   through nginx on rog at repo.maquilinux.org/<YY.MM>/<basearch>/stable;
   testing remains at the matching testing path. Stage and verify a complete
   tree before switching the served generation. Record ship evidence and
   verify served checksums/signatures; keep the legacy repository and download names serving
   during transition. Remote publication is separate from promotion.
6. **Publish images:** qualify the final ISO/rootfs bytes, produce SHA-256
   checksums and have the signer sign the checksum files. The publisher verifies
   signatures and evidence, stages ISO/rootfs plus checksums and detached
   signatures on download.maquilinux.org, then activates the complete generation
   and records ship evidence. `scripts/publish-rootfs.sh` is the existing rootfs
   uploader, not an ISO uploader or a signature/evidence gate; it must not be
   mistaken for the complete proposed procedure. Never alter a qualified image
   after recording its digest.
7. **Publish OCI separately:** push the qualified OCI image from the publisher
   to GHCR under the user's organization using its scoped token; record the
   immutable registry digest and verify it against the approved image evidence.
   A registry failure blocks OCI publication, not local builds or the other
   already verified delivery channels. Do not grant that token to the builder.

**Later subcommands, not available by implication:** the proposed Go surface
includes `maqui-build build`, `maqui-build evidence-manifest`,
`maqui-build promote`, and release/repository publication under
`maqui-build release` / `maqui-build repo`. Signing orchestration and OCI
publication need parity coverage and a human-approved CLI contract too;
cryptographic operations still invoke external tools. Until the hard cutover,
production stays on bash `mql` and the existing scripts (with the limitations
above); Go runs only separately for parity/validation, never as a bash dispatch
replacement. At cutover these operations move together to Go under the name
`mql`, after parity tests are green, and all bash implementation files are
removed together. This document changes none of them.

## Upgrade and rollback

- **Prepare:** retain the current approved binary/bundle, deployment record and
  compatible config/schema. Verify the new signature, checksum and target on
  every host before running it. Test offline parity fixtures without credentials.
  On thinkcentre.lan qualify a disposable build; on rog test signer verification
  without unlocking keys, and publisher dry-runs without public writes.
- **Activate per role:** pause jobs and promotions, install the immutable new
  version, switch the builder pointer first, then the signer and publisher
  pointers on rog. Resume only when all role pins and manifest compatibility
  match the approved rollout. Signer approval stays manual; no unattended key
  unlock. Record the old/new versions and checksums locally.
- **Revert per role:** stop work, restore each role's previous verified pointer
  and compatible local configuration, check hashes again, then retry from a
  clean staging set. Keep partially produced manifests/artifacts as failed-run
  evidence, never relabel them as tested. Revocation overrides rollback: do not
  reinstall a compromised release just because its old signature verifies.
- **Hard bash-to-Go cutover:** take a known-good pre-cutover source/config
  snapshot and retain verified Go bundles; require full parity first. In one
  coordinated maintenance window replace the entry point with Go named `mql`
  on all roles and remove the bash implementation together. No gradual wrapper
  and no deletion during coexistence. If cutover fails, pause all roles and
  explicitly restore the complete pre-cutover deployment from the retained
  snapshot, not isolated bash files beside an incompatible new implementation.
  This rollback is an operator deployment action, not bash retained on main.
- **Published content is separate:** reverting the tool does not undo shipped
  RPMs/images. Promotion is additive and refuses same-name different bytes;
  use a separately approved repository generation restore or a new package
  release with fresh evidence. Retain download generations and OCI digests.

## Decisions for the human

These are open delivery choices, not a reopening of the fixed constraints.

1. **Delivery option.** Options: (a) signed-tag local builds, (b) signed static
   artifact bundles, (c) maquilinux-builder RPM after bootstrap.
   Recommendation: (b) now; smallest runtime footprint on credential hosts.
2. **Go self-hosting timing.** Options: add a golang spec and bootstrap now,
   or later after artifact delivery works. Recommendation: later, as separately
   tracked packaging work; the absent chroot compiler must not be hidden.
3. **Tool-signing key.** Options: a dedicated tool/source signing key, or reuse
   the release signing subkey with explicit policy. Recommendation: a dedicated
   key and independently authenticated public-key publication, limiting release
   trust coupling. This choice remains open; no key is created here.
4. **Version pinning per host.** Options: exact version/hash synchronized across
   roles per promotion, or independently pinned compatible versions.
   Recommendation: synchronize exact pins initially, with explicit compatibility
   evidence before permitting divergence. Never use a moving latest pointer as
   the version policy.
5. **May rog build the tool?** Options: publish/sign only and consume (b), or
   also compile verified source under an unprivileged, credential-free account
   for (a) or reproducibility checks. Recommendation: consume only initially;
   installed Go is not permission to execute source with credentials. Package
   builds remain on thinkcentre.lan under the already fixed builder decision.
6. **Co-located account boundary.** Options: one shared operator account or
   separate signer/publisher accounts and staging permissions on rog.
   Recommendation: separate accounts, explicit human signing and verified
   handoff; acknowledge the shared-host compromise risk. Signer location is
   already decided, not an option in this item.
7. **Rollout cadence.** Options: coordinated maintenance windows with retained
   bundles, or automatic per-host updates. Recommendation: coordinated manual
   rollout and rehearsal of all-role rollback before the hard cutover.

## Out of scope

No Go code, RPM spec, bootstrap compiler, workflow, script, library or host
configuration is changed. This proposal neither installs the tool nor signs,
transfers, promotes or publishes artifacts. It does not provision keys, alter
nginx/DNS, migrate the existing repository or implement generation rollback.
Those actions require separately scoped execution work and the human's delivery
choices. The text-only checks in `tests/builder-delivery-doc.bats` demonstrate
document structure and repository-path accuracy, not binary safety, package
acceptance, guest boot success or release eligibility.
