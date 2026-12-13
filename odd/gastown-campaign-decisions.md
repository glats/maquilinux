# Gas Town campaign decisions (maquilinux, legacy swarm)

> Export of `~/.local/state/gastown/swarm/maquilinux/campaign.json` before retiring
> the legacy `gastown-run` code (T7). The campaign was `STOP`ped 2026-11-26.
> Source: `campaign.json` (14 answered questions, 66 decision entries, 29 learnings, 81 items).

## Answered questions (14)

### Q1 — ledger

**Q:** The roadmap makes ODD files plus Engram mirrors the only task ledger. Gas Town beads would add a second one. Which is authoritative?

**Options:**
- Beads own execution; each bead links its ODD task ID, and ODD keeps specs and evidence (recommended)
- ODD/Engram stay authoritative; beads are throwaway work tickets
- Migrate the ledger to beads and freeze the ODD files as history

**Answer** (2026-11-11T12:47:56.922358933-03:00): Beads own execution; each bead links its ODD task ID, and ODD keeps specs and evidence

### Q2 — build-host

**Q:** Which build machines exist? The known runner is in a restart loop (cli-mvp T9). May we recover it, and can builds get a dedicated host or VM separate from the publisher?

**Options:**
- Recover the existing runner as builder (needs runner registration credentials, done by you)
- Add a dedicated builder host or VM (cost: hardware or hosting; less shared-state risk)
- Builds run only manually on your machine for now (slow, but no CI risk)

**Answer** (2026-11-11T12:47:56.922358933-03:00): Build on every machine available. The builder is thinkcentre.lan (KVM, 4 cores), which is not always on. The same roles will serve future CI pipelines, so builder, signer and publisher must come from runner-local config.

### Q3 — vm-host

**Q:** Which host may run the QEMU/KVM qualification harness, and may it run unattended from CI?

**Options:**
- Your workstation, on manual trigger, results attached to beads
- The build host via a qualify runner label (needs KVM there)
- A separate cloud/VPS with nested virtualization (monthly cost)

**Answer** (2026-11-11T12:47:56.922358933-03:00): Split by workload: thinkcentre.lan (KVM, 4 cores) is the builder and runs the CLI/console qualification (R1 and the headless server path); rog (KVM, 8 cores) runs the graphical desktop qualification once the desktop stage exists. Manual trigger for now; the same roles are meant to back future CI pipelines.

### Q4 — hardware

**Q:** Which physical machines can be wiped for R2 bare-metal tests, and with which firmware?

**Options:**
- One spare x86_64 UEFI machine (recommended minimum)
- A UEFI machine and a legacy-BIOS machine
- None yet: R2 certifies VMs only and bare metal waits

**Answer** (2026-11-13T17:40:10.355149668-03:00): Question 9 of 10 (user, 2026-11-13): hardware. Chosen: the USB disk of thinkcentre.lan (label maquilinux, 119 GB, holds a Maqui 25.4 rootfs from April 2026 with layers/snapshots) is kept as the backup medium and is NOT wiped for install tests; R2 install tests run in VMs (QEMU, BIOS and UEFI with OVMF); real hardware is added later with another disk or machine. Standing requirement from the user: take backups before and after each build of a spec (existing backup flow). Orchestrator finding: the current 26.4 rootfs (thinkcentre /mnt/maquilinux/base, 21 GB, last change 2026-06-04) has no other copy; the tarball on rog and the USB disk are 25.4.

### Q5 — firmware

**Q:** Boot scope for R2:

**Options:**
- BIOS plus UEFI without Secure Boot (recommended)
- UEFI only
- BIOS plus UEFI with Secure Boot through shim (needs a signing arrangement for shim: high cost and a long lead time)

**Answer** (2026-11-13T17:29:51.442728503-03:00): Question 8 of 10 (user, 2026-11-13: 'mi intencion es darle soporte a todo pero partamos por lo mas basico supongo'): firmware. Chosen starting point for R2: BIOS and UEFI without Secure Boot. The long-term intention is to support everything, Secure Boot through shim included, which stays a later goal. Today only BIOS has been validated (R1 under QEMU/KVM), so UEFI must be added and tested.

### Q6 — signing

**Q:** Does a Maqui release signing key exist? Who holds it, and where does signing run?

**Options:**
- Create a new offline primary key plus a signing subkey on the signer host; publish the fingerprint on maquilinux.org (recommended)
- An existing key exists: tell me its fingerprint and custody
- Hardware token (YubiKey or similar) on your machine, manual signing per promotion (safest, slowest)

**Answer** (2026-11-14T21:27:24.504895507-03:00): User decision (2026-11-14) for signing-policy: the signing subkey BB48C18B6EC88389933F17A2EE26817981F8024A expires 2028-11-13 and is rotated 6 months before expiry, around May 2028. The primary 6CB659CAC733F22436B81DB25C5012D739130755 stays offline and certifies the new subkey; old and new subkeys overlap until the old one expires; the published primary fingerprint never changes. The policy must state this schedule, a reminder mechanism so the date cannot be missed (for example a check in the verifier that warns when fewer than 210 days remain), and that rotation is a user-run ceremony with the passphrase typed by the user, never by an agent.

### Q7 — hosting

**Q:** May the prepared nginx change for maquilinux.org (L20, NixOS config branch feat/rog-maquilinux-org) be deployed? Who deploys it?

**Options:**
- You deploy it now; then T17 switches the shipped .repo file (recommended)
- Deploy later; keep shipping glats.org URLs
- Move hosting elsewhere (object storage plus CDN): new cost and migration work

**Answer** (2026-11-14T21:26:10.138970928-03:00): User decision (2026-11-14): the only repository endpoint from now on is repo.maquilinux.org. repo.glats.org and every other legacy name are to be dropped and removed from the shipped .repo file, mql defaults (mql.conf MQL_REPO_URL, lib/common.sh), workflows and docs (agent_docs/release-engineering.md, agent_docs/mql-cli-reference.md, docs/DISTRO-IDENTITY.md, docs/agents/standalone-developer.md). Verified today: both domains serve the same repository (repomd.xml returns 200 on both), and SOURCES/maquilinux.repo plus mql.conf still point to repo.glats.org. Ordering constraint for endpoint-switch: an install can only receive the new maquilinux-release (which carries the new .repo) through the endpoint it already has, so the old name must keep answering until the new package is published and the user's own machines (rog, thinkcentre, the 25.4 and 26.4 rootfs images) have migrated. The code and docs switch to the new name now; turning the old name off in nginx is a separate trusted step that belongs to the user, after those migrations, and is not part of any swarm item.

### Q8 — registry

**Q:** Where should the official OCI base image be published?

**Options:**
- GHCR under the existing GitHub org (free, tied to GitHub)
- Docker Hub (most discoverable; rate limits and an account needed)
- Self-hosted registry on maquilinux.org (portable; you operate it)
- Quay.io

**Answer** (2026-11-13T17:09:35.929411057-03:00): Question 3 of 10 (user, 2026-11-13): registry. Chosen: GHCR under the user's GitHub organization for the official OCI base image. The image is only pushed there; building does not depend on GitHub.

### Q9 — container-contract

**Q:** Process contract for the container base:

**Options:**
- No init: the app is PID 1, minimal package set, dnf included (recommended; Fedora/Alpine-like)
- Optional tini/dumb-init entrypoint
- OpenRC inside containers (not recommended: heavy, fights the runtime)

**Answer** (2026-11-13T17:27:31.311980252-03:00): Question 4 of 10, confirmed (user, 2026-11-13), replaces the earlier answer: the official container image is the openrc flavor: OpenRC is inside, the default command is a shell (docker run -it gives a shell, docker run maqui nginx starts nginx), and the system-container mode is available with --entrypoint /sbin/init. The tag names the flavor, for example maqui:26.4-openrc. Other inits are separate flavors that forks add; the team supports only OpenRC. The image is a public community artifact published to GHCR only with the user's explicit authorization.

### Q10 — legacy-split

**Q:** Confirm cli-mvp L42: exercise the filesystem + maquilinux v2 + release split in a disposable copy, build the missing RPMs, and fix only demonstrated preservation failures?

**Options:**
- Yes, as scoped in L42
- Yes, but first move the harness into committed scripts so it is reproducible
- No: rebase R1 on a fresh image without the v1 legacy package

**Answer** (2026-11-13T17:27:31.311980252-03:00): Question 6 of 10 (user, already given on 2026-10-23, odd/tasks/cli-mvp.md L43, applied not re-asked): legacy split. Chosen: yes, as scoped in L42. Exercise the filesystem + maquilinux v2 + maquilinux-release split in a fresh disposable copy, build the missing family RPMs and fix only demonstrated ownership, configuration and log-preservation failures; a single checked DNF upgrade transaction, no erase-first, replacefiles or allowerasing, preservation tests with synthetic fixtures and snapshot-based rollback. This does not authorize migrating real machines or accessing credentials.

### Q11 — release-policy

**Q:** Support policy behind YY.MM:

**Options:**
- Two releases a year; each supported until the next one plus 3 months (recommended for a small team)
- Yearly release, 13 months of support
- Biannual releases plus a 2-year LTS (Distro.md; heavy maintenance load)

**Answer** (2026-11-14T21:24:18.925964898-03:00): User decision (2026-11-14), asked twice: the support window follows Distro.md section 1.2 exactly as written, and the user pasted it as the answer: two release points per year (1.2.1 Biannual) and an LTS with a two-year span (1.2.2). Distro.md does NOT state how long a non-LTS release is supported; no number was chosen. release-policy-doc must quote section 1.2 verbatim, must not invent a duration, and must list the non-LTS support length, the date of the first LTS and the security-response process as OPEN items. If it needs a working reading, it may state 'a non-LTS release is supported until the next release point' labelled as an assumption pending the user's confirmation.

### Q12 — installer

**Q:** Installer for R2:

**Options:**
- Terminal installer script in mql/maqui-install, with a disk-safety plan and dry run (recommended first; Alpine-like)
- Calamares from the start (needs Qt and the graphics stack: belongs to R4)
- Terminal installer now, Calamares added in R4

**Answer** (2026-11-13T17:21:25.847229113-03:00): Question 5 of 10 (user, 2026-11-13): installer for R2. Chosen: a terminal installer now, with a disk-safety plan and a dry run that writes nothing (Alpine style); Calamares arrives later with the desktop (R4), because it needs Qt and the graphics stack.

### Q13 — desktop

**Q:** R4 desktop and seat stack (open since distro-quality-stack T7/T9):

**Options:**
- Decide at R4 start, after the base is proven (recommended)
- MATE plus elogind (X11-first, lighter)
- Cinnamon plus elogind (Distro.md)
- Wayland compositor (e.g. Xfce/LXQt Wayland) plus seatd

**Answer** (2026-11-13T17:40:38.257797552-03:00): Question 10 of 10 (user, 2026-11-13): desktop and seat stack for R4. Chosen: decide at the start of R4, after the base is proven. Server, installation and images (R1-R3) come first; the desktop items wait.

### Q14 — capacity

**Q:** Who maintains this, and how many hours a week? Is GitHub the official forge for issues and PRs from outside contributors?

**Options:**
- Just you, part time: keep the official package set small
- You plus named co-maintainers
- Recruit packagers after R2; GitHub is the forge

**Answer** (2026-11-11T12:47:56.922358933-03:00): One maintainer, part time, only while the builder laptop is powered on: the swarm must stop cleanly at shutdown and resume by itself at boot. GitHub is the official forge for now. One repository per spec may come later when there are many specs; keep one repository until then.

## Decisions (deduplicated)

- **2026-11-11T11:25:38.707737618-03:00** — `note`: --question ledger Beads own execution; each bead links its ODD task ID, and ODD keeps specs and evidence

- **2026-11-11T11:25:38.707737618-03:00** — `note`: --question capacity One maintainer, part time, only while the builder laptop is powered on: the swarm must stop cleanly at shutdown and resume by itself at boot. GitHub is the official forge for now. One repository per spec may come later when there are many specs; keep one repository until then.

- **2026-11-11T11:25:38.707737618-03:00** — `note`: --question build-host Build on every machine available. The builder is a laptop that is not always on. The same roles will serve future CI pipelines, so builder, signer and publisher must come from runner-local config.

- **2026-11-11T12:46:49.017518868-03:00** — `note`: --question vm-host Split by workload: thinkcentre.lan (KVM, 4 cores) is the builder and runs the CLI/console qualification (R1 and the headless server path); rog (KVM, 8 cores) runs the graphical desktop qualification once the desktop stage exists. Manual trigger for now; the same roles are meant to back future CI pipelines.

- **2026-11-11T12:47:56.922358933-03:00** — `The roadmap makes ODD files plus Engram mirrors the only task ledger. Gas Town beads would add a second one. Which is authoritative?`: Beads own execution; each bead links its ODD task ID, and ODD keeps specs and evidence

- **2026-11-11T12:47:56.922358933-03:00** — `Who maintains this, and how many hours a week? Is GitHub the official forge for issues and PRs from outside contributors?`: One maintainer, part time, only while the builder laptop is powered on: the swarm must stop cleanly at shutdown and resume by itself at boot. GitHub is the official forge for now. One repository per spec may come later when there are many specs; keep one repository until then.

- **2026-11-11T12:47:56.922358933-03:00** — `Which build machines exist? The known runner is in a restart loop (cli-mvp T9). May we recover it, and can builds get a dedicated host or VM separate from the publisher?`: Build on every machine available. The builder is thinkcentre.lan (KVM, 4 cores), which is not always on. The same roles will serve future CI pipelines, so builder, signer and publisher must come from runner-local config.

- **2026-11-11T12:47:56.922358933-03:00** — `Which host may run the QEMU/KVM qualification harness, and may it run unattended from CI?`: Split by workload: thinkcentre.lan (KVM, 4 cores) is the builder and runs the CLI/console qualification (R1 and the headless server path); rog (KVM, 8 cores) runs the graphical desktop qualification once the desktop stage exists. Manual trigger for now; the same roles are meant to back future CI pipelines.

- **2026-11-11T12:49:48.616930413-03:00** — `which items to pursue`: arch-table service-macros evidence-manifest roles-not-machines ci-dedupe release-tags identity-reconcile

- **2026-11-11T22:40:16.984517-03:00** — `autonomous run`: User asked to intervene as little as possible. The swarm base was advanced with the gate-accepted branches (ma-d8k, ma-glg, ma-dms, ma-7i5, ma-w31, ma-ujw, ma-rg8, ma-a57) after the trusted checks passed on the combined result. ci-dedupe and evidence-manifest were reopened because their branches conflicted when integrated. Items that need user decisions, and arch-table (blocked, awaiting user review), stay out. Nothing leaves the swarm staging.

- **2026-11-12T14:40:53.894316875-03:00** — `approve arch-table`: approved by the user with gastown/ma-dms

- **2026-11-12T14:40:53.894316875-03:00** — `new direction`: Direction from the user, not a task yet. Future builder in Go instead of growing bash scripts (mql, lib/*.sh; scripts/evidence-manifest.sh is already 600+ lines). Goals: one static stdlib-only binary (the gate runs offline with GOPROXY=off), testable with go test, cross-compiles for arm64, and transportable: it must run the same by hand on the builder host, in a GitHub self-hosted runner or in any other CI, so the builder must not depend on GitHub. Propose items for: the design of the Go builder and what to port first (evidence manifest, lint, arch table), the runner model (self-hosted runner on the builder host versus alternatives, and which privileges chroot and overlay builds need), and how this ties to final deployment. Mark every decision that is the human's.

- **2026-11-12T14:45:55.397652398-03:00** — `which items to pursue`: arch-refactor-repo-vm arch-refactor-lint-audit lint-spec-arch porting-doc vm-harness-commit go-builder-design runner-model-doc

- **2026-11-12T14:45:55.397652398-03:00** — `note`: Run go-builder-design and runner-model-doc as proposals only: they are the research the user asked for, and the user decides after reading them. Do not start any Go code, and nothing else proceeds from them without a new selection by the user.

- **2026-11-12T18:46:11.179970779-03:00** — `unblock porting-doc`: Resuming after a sandbox restart. The three blocked items stalled because a NixOS rebuild replaced /etc/passwd under the running sandboxes; their work was not at fault. Continue them.

- **2026-11-12T20:51:37.084850857-03:00** — `note`: Decision by the user (2026-11-12): the builder will be written in Go. Adopt the recommendations of docs/go-builder.md: a distinct binary name during the transition, bash mql stays the entry point until parity tests pass, the gate runs go test through bats, external tools only behind one executor interface. Contract and clean buildroot come before porting more bash.

- **2026-11-12T20:51:37.084850857-03:00** — `new direction`: User approved building the builder in Go with this architecture, in this order. (1) Build request and result contract: a request (spec, source hashes, architecture, base image digest, roles) yields RPMs, SRPM, logs and an evidence manifest that ties every RPM to its inputs. (2) A clean buildroot per build, created from the spec's declared BuildRequires instead of the shared mutable MQL_ROOTFS, with the build order computed from the specs (replace the hard-coded RPM_SEQUOIA_CHAIN in lib/audit.sh). (3) A rootless sandbox with user namespaces, using a narrow sudo helper as a bridge, after verifying unprivileged overlayfs on the builder host. (4) One native builder per architecture, no cross-compilation; i686 stays multilib inside the x86_64 builder. (5) Signer and publisher are separate roles with staged promotion; no hub or database scheduler, builders pull requests. Constraints: one static stdlib-only binary (the gate runs offline), external tools (rpmbuild, createrepo_c, mount, chroot, qemu, gpg) only behind one executor interface, and tests for the build path, which has none today. Propose additional items only for what the existing go-* items do not already cover; the contract and the clean buildroot come before porting more bash.

- **2026-11-12T21:05:16.752673157-03:00** — `autopilot`: on

- **2026-11-12T21:06:47.441523695-03:00** — `which items to pursue`: go-skeleton-gate spec-deps-parse buildroot-base-doc pull-queue-doc builder-delivery-doc

- **2026-11-12T21:06:47.441523695-03:00** — `note`: User approved (2026-11-12): proceed with go-skeleton-gate, spec-deps-parse and the three design documents (buildroot-base-doc, pull-queue-doc, builder-delivery-doc), following the Go builder architecture already recorded. The documents are proposals: they list options and recommendations and the user decides after reading them. Privileged runs (userns-probe-run, priv-helper) and the cutover of existing scripts (go-manifest-cutover) stay with the user.

- **2026-11-13T13:14:26.201891537-03:00** — `unblock go-skeleton-gate`: Resuming after a restart: lint-spec-arch stalled because the supervisor was interrupted, not because of its work. Continue it.

- **2026-11-13T16:51:56.713964404-03:00** — `note`: Decision 1 of 12 (user, 2026-11-13, docs/go-builder.md): binary name. Chosen: a distinct name such as maqui-build during coexistence with the bash mql, which takes over the name mql at cutover. mql in bash stays the entry point and delegates subcommands to the new binary.

- **2026-11-13T16:53:14.825953578-03:00** — `note`: Decision 2 of 12 (user, 2026-11-13, docs/go-builder.md): Go version floor. Chosen: Go 1.26, the version already installed on rog, thinkcentre and the gate (go1.26.10). Decision 6 of 12 is settled by evidence, not by choice: the Go toolchain go1.26.10 is present in the gate environment, on rog and on thinkcentre; it is absent inside the Maqui chroot and the distribution has no Go spec yet.

- **2026-11-13T16:54:08.353266194-03:00** — `note`: Decision 3 of 12 (user, 2026-11-13, docs/go-builder.md): coexistence. Chosen: hard switch (option c), not the recommended subcommand-by-subcommand delegation. Consequences recorded: the bash mql stays untouched until the cutover day, there is no delegation shim inside mql, the Go builder is developed as a whole behind its own name and parity tests against the bash outputs must be green before the switch; all bash files are removed at cutover (this settles decision 5 of 12 in effect). The risk the user accepted: the build and chroot path has no tests today, so the parity suite is the safety net.

- **2026-11-13T16:54:08.353266194-03:00** — `note`: Decision 4 of 12 (user, 2026-11-13, docs/go-builder.md): how Go tests reach the gate. Chosen: bats runs go test offline, one harness, no change to the swarm checks. Decision 5 of 12 (when bash files are deleted) follows from decision 3: all bash files are removed at the cutover; the user may override it.

- **2026-11-13T16:56:18.717093193-03:00** — `note`: Decision 7 of 12 (user, 2026-11-13, docs/runner-model.md, runner decision 1): where the build runs. Chosen: the builder runs directly (by hand, systemd or ssh) and GitHub is used only where it is genuinely needed. The builder never depends on GITHUB_* variables and the self-hosted runner is not the build path.

- **2026-11-13T16:56:44.64830498-03:00** — `note`: Decision 8 of 12 (user, 2026-11-13, docs/runner-model.md, runner decision 2): privileges for the build. Chosen: a narrow sudoers helper with a fixed command list for now. Rootless user namespaces were rejected for now because file ownership, device nodes and setuid root files in RPM payloads are corrupted; a VM per build is too costly for one part-time maintainer. The earlier orchestrator advice to go rootless is corrected by this.

- **2026-11-13T16:57:09.684778879-03:00** — `note`: Decision 9 of 12 (user, 2026-11-13, docs/runner-model.md, runner decision 3): pull requests from forks. Chosen: never run on the self-hosted runner; forks only pass through lint.yml on GitHub-hosted runners, as today.

- **2026-11-13T16:57:35.67149422-03:00** — `note`: Decision 10 of 12 (user, 2026-11-13, docs/runner-model.md, runner decision 4): where the signer runs. Chosen: the maintainer's own machine, signing manually at each promotion, so the signing key never lives on an always-on server. This replaces the document's recommendation of a dedicated host, which does not exist today. The signer must stay off the build runner and off rog.

- **2026-11-13T16:58:00.82968324-03:00** — `note`: Decision 11 of 12 (user, 2026-11-13, docs/runner-model.md, runner decision 5): where the publisher runs. Chosen: rog receives signed RPMs from the maintainer's machine and publishes them; the testing to stable promotion runs there with its evidence manifest. rog holds publishing credentials only, never the signing key, and is separate from the signer and the builder.

- **2026-11-13T16:58:28.16909987-03:00** — `note`: Decision 12 of 12 (user, 2026-11-13, docs/runner-model.md, runner decision 6): the old GitHub runner. Chosen: switch it off and register none for now. The broken github-runner.service on rog (user service, not declared in Nix, 1252 failed restarts) was stopped and disabled; its unit file was kept. A clean runner is registered only if some flow genuinely needs one. Consequence: ci-thin-workflows, which thins workflows for a self-hosted runner, no longer matches decisions 7, 9 and 12.

- **2026-11-13T17:01:54.430542839-03:00** — `Does a Maqui release signing key exist? Who holds it, and where does signing run?`: Question 1 of 10 (user, 2026-11-13): signing. Chosen: create a new key used only for releases: an offline primary key plus a signing subkey, identity @maquilinux.org, kept off rog (consistent with decision 10: manual signing on the maintainer's own machine); its fingerprint is published on the site. The existing keys F2008A80753F302A (security@maqui-linux.org) and F073E9165315F765 (packages@glats.org) live on rog and are not the official release key; RPMs signed with them must be re-signed or declared legacy. The user generates and holds the key; no agent creates or touches key material.

- **2026-11-13T17:08:18.371530034-03:00** — `May the prepared nginx change for maquilinux.org (L20, NixOS config branch feat/rog-maquilinux-org) be deployed? Who deploys it?`: Question 2 of 10 (user, 2026-11-13): hosting. Chosen: deploy the prepared nginx change that serves the Maqui repo and downloads on maquilinux.org (repo.maquilinux.org, download.maquilinux.org, and maquilinux.org redirecting to download). It was reviewed, merged into the NixOS master (65613bd1) and the user deploys it with the next build of rog; the glats.org names keep serving during the transition. Not verified: that the Cloudflare DNS token in sops covers the maquilinux.org zone, which the new wildcard certificate needs.

- **2026-11-13T17:09:35.929411057-03:00** — `Where should the official OCI base image be published?`: Question 3 of 10 (user, 2026-11-13): registry. Chosen: GHCR under the user's GitHub organization for the official OCI base image. The image is only pushed there; building does not depend on GitHub.

- **2026-11-13T17:10:03.273159451-03:00** — `Process contract for the container base:`: Question 4 of 10 (user, 2026-11-13): container process contract. Chosen: OpenRC inside the container, not the recommended no-init (application is PID 1) contract. Consequences recorded for the planner: the official image behaves like a system container (LXC or Incus style) rather than a Docker application image; it is heavier; under Docker the entrypoint is the init so applications run as services, and the image must work with a runtime that may fight an init as PID 1 (OpenRC needs its container mode, rc_sys, and services keyworded for containers). A minimal no-init variant is not excluded later but is not part of this decision. The init must stay replaceable for forks.

- **2026-11-13T17:21:25.847229113-03:00** — `Installer for R2:`: Question 5 of 10 (user, 2026-11-13): installer for R2. Chosen: a terminal installer now, with a disk-safety plan and a dry run that writes nothing (Alpine style); Calamares arrives later with the desktop (R4), because it needs Qt and the graphics stack.

- **2026-11-13T17:27:31.311980252-03:00** — `Process contract for the container base:`: Question 4 of 10, confirmed (user, 2026-11-13), replaces the earlier answer: the official container image is the openrc flavor: OpenRC is inside, the default command is a shell (docker run -it gives a shell, docker run maqui nginx starts nginx), and the system-container mode is available with --entrypoint /sbin/init. The tag names the flavor, for example maqui:26.4-openrc. Other inits are separate flavors that forks add; the team supports only OpenRC. The image is a public community artifact published to GHCR only with the user's explicit authorization.

- **2026-11-13T17:27:31.311980252-03:00** — `Confirm cli-mvp L42: exercise the filesystem + maquilinux v2 + release split in a disposable copy, build the missing RPMs, and fix only demonstrated preservation failures?`: Question 6 of 10 (user, already given on 2026-10-23, odd/tasks/cli-mvp.md L43, applied not re-asked): legacy split. Chosen: yes, as scoped in L42. Exercise the filesystem + maquilinux v2 + maquilinux-release split in a fresh disposable copy, build the missing family RPMs and fix only demonstrated ownership, configuration and log-preservation failures; a single checked DNF upgrade transaction, no erase-first, replacefiles or allowerasing, preservation tests with synthetic fixtures and snapshot-based rollback. This does not authorize migrating real machines or accessing credentials.

- **2026-11-13T17:27:59.961062073-03:00** — `Support policy behind YY.MM:`: Question 7 of 10 (user, 2026-11-13: 'es parecido a ubuntu pero se supone que esta descritos en Los documentos'): release policy. Chosen: follow Distro.md section 1.2: two release points per year, if possible, plus an LTS with a two-year span, with a rolling development repository snapshotted and frozen (bug and security fixes only) before each release; versions stay YY.MM. Not defined by the documents and left to the release-policy-doc proposal: how long a non-LTS release is supported, when the first LTS is cut, and the security-response process. Recorded concern: two supported branches in parallel is a heavy load for one part-time maintainer; the documents say 'if possible'.

- **2026-11-13T17:29:51.442728503-03:00** — `Boot scope for R2:`: Question 8 of 10 (user, 2026-11-13: 'mi intencion es darle soporte a todo pero partamos por lo mas basico supongo'): firmware. Chosen starting point for R2: BIOS and UEFI without Secure Boot. The long-term intention is to support everything, Secure Boot through shim included, which stays a later goal. Today only BIOS has been validated (R1 under QEMU/KVM), so UEFI must be added and tested.

- **2026-11-13T17:40:10.355149668-03:00** — `Which physical machines can be wiped for R2 bare-metal tests, and with which firmware?`: Question 9 of 10 (user, 2026-11-13): hardware. Chosen: the USB disk of thinkcentre.lan (label maquilinux, 119 GB, holds a Maqui 25.4 rootfs from April 2026 with layers/snapshots) is kept as the backup medium and is NOT wiped for install tests; R2 install tests run in VMs (QEMU, BIOS and UEFI with OVMF); real hardware is added later with another disk or machine. Standing requirement from the user: take backups before and after each build of a spec (existing backup flow). Orchestrator finding: the current 26.4 rootfs (thinkcentre /mnt/maquilinux/base, 21 GB, last change 2026-06-04) has no other copy; the tarball on rog and the USB disk are 25.4.

- **2026-11-13T17:40:38.257797552-03:00** — `R4 desktop and seat stack (open since distro-quality-stack T7/T9):`: Question 10 of 10 (user, 2026-11-13): desktop and seat stack for R4. Chosen: decide at the start of R4, after the base is proven. Server, installation and images (R1-R3) come first; the desktop items wait.

- **2026-11-14T00:04:03.251805785-03:00** — `new direction`: Standing requirement from the user: a backup of the build rootfs must be taken before and after every build of a spec. Finding on 2026-11-14: the existing automatic pre-build backup is broken. The two backups of 2026-06-04 in thinkcentre's ~/maqui-backups are truncated (xz: Unexpected end of input, 1768 archive entries against 566813 files in the live base), no backup has a .meta file, and the last intact backup is from 2026-05-08. Cause candidates seen in lib/backup.sh: tar runs as the invoking user, its errors are discarded with 2>/dev/null, xz runs single threaded, and the destination is the same disk as the rootfs. Propose items that make backups trustworthy: run with the privileges the rootfs needs, write to a destination on a different disk than the rootfs, never swallow errors, verify every archive (xz -t, entry count against the source, a sha256 sidecar) and only then write the metadata, refuse to start a spec build when the pre-build backup is not verified, take the post-build backup the same way, and add tests with fixtures for the failure cases. The backups stay the maintainer's data: a build step may create and verify them but never delete or prune them.

- **2026-11-14T20:03:03.576993174-03:00** — `note`: Amendment to decision 10 and to the signing answer (user, 2026-11-14: 'la maquina va a ser rog mientras'): until the user has another machine, the release signing machine is rog. Conditions recorded: a dedicated keyring (GNUPGHOME=~/.gnupg-maqui-release) kept apart from personal keys; the primary key stays offline and only the signing subkey lives on rog; a strong passphrase typed only by the user, with a short agent cache; the user types the passphrase, no agent creates, unlocks or uses key material. Known risk: rog also runs the swarm and agent sessions as the same user; the swarm sandbox refuses to mount ~/.gnupg, but processes outside the sandbox are not confined. Move signing to a separate machine when one exists.

- **2026-11-14T20:06:48.05733987-03:00** — `note`: Backup evidence (orchestrator, 2026-11-14): the first valid backup of the 26.4 build rootfs was taken with mql backup create pre-first-26.4, run as root on thinkcentre with XZ_OPT=-T0 -3, and written to the USB disk (label maquilinux) under maqui-backups/ as maquilinux-20261114-000154-pre-first-26.4.tar.xz, 6.7 GB, sha256 a7001fd38ac23a8523e0f1caa8ea1647fff4c617f35f1612af8bc9bfcd51c8ab. Verified: xz -t OK, 566813 archive entries equal to the 566813 files of the live base, sidecar .sha256 written; the disk was left unmounted. The USB disk's April 25.4 rootfs was not touched. The backups of 2026-06-04 on thinkcentre's internal disk are truncated and not usable.

- **2026-11-14T20:23:14.797578216-03:00** — `Does a Maqui release signing key exist? Who holds it, and where does signing run?`: Signing key created (user, 2026-11-14, with scripts/release-key-ceremony.sh on rog): primary key fingerprint 6CB659CAC733F22436B81DB25C5012D739130755, RSA 4096, certify only, no expiry, identity 'Maqui Linux Release <release@maquilinux.org>'; signing subkey BB48C18B6EC88389933F17A2EE26817981F8024A, RSA 4096, expires 2028-11-13. The public key is ~/RPM-GPG-KEY-maquilinux. The offline backup of the primary and subkeys and the revocation certificate are in /run/media/stuff/maqui-release-offline on rog (a different disk from the system disk), mode 600 in a 700 directory. The ceremony verified the backup by importing it into a temporary keyring and signing with the passphrase. The key is held on rog (amendment to decision 10). Pending: strip-primary on rog so the working keyring keeps only the signing subkey. No agent handled the passphrase or any key material.

- **2026-11-14T20:24:11.283544104-03:00** — `new direction`: The user created the new release key on 2026-11-14: primary fingerprint 6CB659CAC733F22436B81DB25C5012D739130755, signing subkey BB48C18B6EC88389933F17A2EE26817981F8024A (expires 2028-11-13), public key at ~/RPM-GPG-KEY-maquilinux on rog. Facts found in the published repository: 269 RPMs, of which 138 are signed with F2008A80753F302A, 31 with D8B34636E6A25C8C (the key the maquilinux-release package ships in SOURCES/RPM-GPG-KEY-maquilinux, created 2026-06-02) and 100 carry no signature, while SOURCES/maquilinux.repo sets gpgcheck=1, so a verified install would reject 238 of the 269 packages. scripts/batch-sign-rpms.sh selects its key by the name 'Maqui Linux <security@maqui-linux.org>'. Propose items, preparation only: select the signing key by fingerprint in batch-sign-rpms.sh with tests that use a throwaway key; make maquilinux-release ship the new public key and keep the old ones so existing installs still verify the packages signed before; a verification script that lists every RPM of a repository tree with the key that signed it and fails on unsigned ones, tested with fixtures; the re-signing plan as a documented procedure and a dry-run mode that prints what it would sign without signing; and how users migrate trust to the new key. Constraints: no agent handles the passphrase or any key material; the real re-signing run, the replacement of the public key on repo.maquilinux.org and any publication are the user's, in that order (re-sign first, then publish the key and the release package, otherwise the published key would not verify the published packages).

- **2026-11-14T20:26:53.259229986-03:00** — `Does a Maqui release signing key exist? Who holds it, and where does signing run?`: Signing key creation verified by the user on rog (2026-11-14): strip-primary completed, the working keyring ~/.gnupg-maqui-release holds only the signing subkey BB48C18B6EC88389933F17A2EE26817981F8024A (sec# on the primary 6CB659CAC733F22436B81DB25C5012D739130755), and a clearsign test with that subkey, typed by the user, produced a signed message. Agent cache in that keyring is 60 s default and 300 s maximum. Still not done and belonging to the user: re-sign the repository RPMs (238 of 269 currently fail gpgcheck=1: 138 signed with F2008A80753F302A, 100 unsigned, plus the 31 signed with D8B34636E6A25C8C verify only against the shipped key), then replace the public key on repo.maquilinux.org and ship it in maquilinux-release, in that order.

- **2026-11-14T21:20:57.759306073-03:00** — `unblock ci-thin-workflows`: Decision by the user (2026-11-14): rewrite the two blocked items so they fit the decisions taken since they were proposed, then make them selectable. ci-thin-workflows: the build runs directly on the build host and GitHub is used only where it is needed (decision 7/9/12 in docs/runner-model.md); forks never run on the self-hosted runner and run lint only; no runner is registered on rog. Rewrite it for that model or replace it with the smallest item that serves it. lint-spec-arch: align it with the approved arch table (docs/PORTING.md and the arch-table item) so the lint checks that table instead of a hard-coded list. Keep each item to one deliverable with its own checks, and say in the reply which items you rewrote.

- **2026-11-14T21:22:42.871339066-03:00** — `Does a Maqui release signing key exist? Who holds it, and where does signing run?`: User decision (2026-11-14): maquilinux-release keeps BOTH legacy public keys that sign published RPMs today, D8B34636E6A25C8C (31 RPMs, shipped by the package now) and F2008A80753F302A (138 RPMs), next to the new release key 6CB659CAC733F22436B81DB25C5012D739130755, so existing installs keep verifying during the transition. Revoking the old keys is a later, separate user decision. This applies to release-pubkey-import, release-pkg-multikey and key-trust-migration-doc.

- **2026-11-14T21:24:18.925964898-03:00** — `Support policy behind YY.MM:`: User decision (2026-11-14), asked twice: the support window follows Distro.md section 1.2 exactly as written, and the user pasted it as the answer: two release points per year (1.2.1 Biannual) and an LTS with a two-year span (1.2.2). Distro.md does NOT state how long a non-LTS release is supported; no number was chosen. release-policy-doc must quote section 1.2 verbatim, must not invent a duration, and must list the non-LTS support length, the date of the first LTS and the security-response process as OPEN items. If it needs a working reading, it may state 'a non-LTS release is supported until the next release point' labelled as an assumption pending the user's confirmation.

- **2026-11-14T21:26:10.138970928-03:00** — `May the prepared nginx change for maquilinux.org (L20, NixOS config branch feat/rog-maquilinux-org) be deployed? Who deploys it?`: User decision (2026-11-14): the only repository endpoint from now on is repo.maquilinux.org. repo.glats.org and every other legacy name are to be dropped and removed from the shipped .repo file, mql defaults (mql.conf MQL_REPO_URL, lib/common.sh), workflows and docs (agent_docs/release-engineering.md, agent_docs/mql-cli-reference.md, docs/DISTRO-IDENTITY.md, docs/agents/standalone-developer.md). Verified today: both domains serve the same repository (repomd.xml returns 200 on both), and SOURCES/maquilinux.repo plus mql.conf still point to repo.glats.org. Ordering constraint for endpoint-switch: an install can only receive the new maquilinux-release (which carries the new .repo) through the endpoint it already has, so the old name must keep answering until the new package is published and the user's own machines (rog, thinkcentre, the 25.4 and 26.4 rootfs images) have migrated. The code and docs switch to the new name now; turning the old name off in nginx is a separate trusted step that belongs to the user, after those migrations, and is not part of any swarm item.

- **2026-11-14T21:27:24.504895507-03:00** — `Does a Maqui release signing key exist? Who holds it, and where does signing run?`: User decision (2026-11-14) for signing-policy: the signing subkey BB48C18B6EC88389933F17A2EE26817981F8024A expires 2028-11-13 and is rotated 6 months before expiry, around May 2028. The primary 6CB659CAC733F22436B81DB25C5012D739130755 stays offline and certifies the new subkey; old and new subkeys overlap until the old one expires; the published primary fingerprint never changes. The policy must state this schedule, a reminder mechanism so the date cannot be missed (for example a check in the verifier that warns when fewer than 210 days remain), and that rotation is a user-run ceremony with the passphrase typed by the user, never by an agent.

- **2026-11-14T21:31:27.189666385-03:00** — `new direction`: User decision (2026-11-14) on backup strategy for the build host thinkcentre.lan, chosen from evidence: the system disk is a 458 GB NVMe with 250 GB free, xfs with reflink=1; the live rootfs base /mnt/maquilinux/base is 21 GB uncompressed; a full tar.xz backup is 6.7 GB, so the rule 'before and after every spec build' would cost 13 GB per build and fills the free space in about 19 builds. Chosen strategy C. (1) Before and after EVERY spec build, take a reflink snapshot of the base on the same xfs filesystem (cp -a --reflink=always, preserving ownership, xattrs, device nodes and hard links; verify with a checksum manifest), through the narrow privileged helper verbs; instant and near zero space. (2) Full tar.xz backups only at milestones (before a release, before a risky change, and on request), written to the USB disk labelled maquilinux, verified with xz -t, tar -t and a sha256 sidecar. (3) Nothing is ever deleted or pruned by any agent or code path; backups are the user's data. Snapshots protect against a bad build but not a disk failure, so the milestone tar.xz on the USB is the disk-failure protection; say so in the docs. Not decided and left alone: the SATA disk sda (500 GB HDD, partition sda2 of unknown content, must not be touched or formatted) and any copy on rog. Update the proposed backup items to match: backup-create-strict and backup-verify cover the milestone tar.xz; build-backup-gate uses the reflink snapshot per build and refuses to build when the pre-build snapshot cannot be verified; backup-destination-guard applies to the milestone destination; backup-no-delete-guard must also cover snapshot directories; backup-trusted-run records the current state of ~/maqui-backups, where six April archives all have the identical size 2694334460 bytes (a strong sign of truncation) and none may be deleted. Say which items you changed.

- **2026-11-14T21:33:24.755976843-03:00** — `which items to pursue`: signing-policy release-policy-doc endpoint-switch

- **2026-11-14T21:35:35.310030908-03:00** — `unblock release-policy-doc`: Decisions by the user for the three blocked items, 2026-11-14; all are final and already recorded in the campaign answers (questions signing, release-policy, hosting). signing-policy: key custody is the maintainer machine rog with a dedicated keyring; the primary 6CB659CAC733F22436B81DB25C5012D739130755 stays offline and certifies, only the signing subkey BB48C18B6EC88389933F17A2EE26817981F8024A lives on rog (cache 60 s default, 300 s max, passphrase typed by the user); the subkey is rotated 6 months before its expiry 2028-11-13, around May 2028; maquilinux-release keeps both legacy public keys D8B34636E6A25C8C and F2008A80753F302A next to the new one; revoking old keys is a later user decision; no agent ever handles the passphrase or key material. release-policy-doc: quote Distro.md section 1.2 verbatim (two release points per year, LTS of two years), version names stay YY.MM, do not invent a non-LTS support duration and list it, the first LTS date and the security-response process as OPEN items; the working assumption 'supported until the next release point' may be written only if labelled as an assumption. endpoint-switch: repo.maquilinux.org is the only endpoint; remove repo.glats.org from the shipped .repo, mql.conf, lib/common.sh, workflows and docs; the old name keeps answering in nginx until the user turns it off after migrating rog, thinkcentre and the 25.4 and 26.4 rootfs images, which is a separate user step. Proceed with all three.

- **2026-11-14T23:06:55.151308275-03:00** — `review`: Host config fixed by the user's orchestrator at 23:03 local: settings/agents.json had only the three presets written at init (claude-opus and the two ollama-cloud agents) and lacked opencode-openai-gpt-6-1-sol-medium and opencode-openai-gpt-6-luna-medium, so role_agents[polecat] fell back to claude (exit 127). Both openai presets are now in town/settings/agents.json and a one-word probe of each answers ok inside the sandbox. The scheduler circuit breaker tripped on ma-c0l (context ma-wisp-3tc failed 3 times, circuit-broken). Please reset that circuit breaker and re-dispatch builder-delivery-doc (ma-c0l) with gt sling --merge=local, then let the supervisor start the rest. Do not edit town settings. Report in your reply whether a polecat session actually started, with the agent name from gt polecat list, so the human can tell a live worker from a dispatch that failed again.

- **2026-11-14T23:32:38.887115467-03:00** — `review`: The user rebuilt gastown-run and the supervisor was restarted at 02:25 UTC (builder-delivery-doc is already verified and done). The polecat maquilinux/obsidian holding ma-lho (lint-spec-arch) is now stalled in recovery and does not resume by itself. Please recover it: inspect the worktree for uncommitted work and keep it, then restart or re-sling ma-lho with --merge=local so a live polecat session continues the item. Do not edit town settings. Report whether polecat list shows it working, so the human can tell a live worker from a stalled one.

- **2026-11-16T15:13:35.54928255-03:00** — `unblock release-policy-doc`: endpoint-switch (ma-gpf): the work is finished as commit 49962f7 on branch polecat/obsidian/ma-gpf+offline in the rig repository; it only never reached the gate because the worker read 'no pushing' as forbidding the local push that gt done does. Do not redo the work. Deliver that exact commit: push it to the local staging remote (file://, not network) under a polecat/ branch so the trusted gate evaluates it, or re-sling ma-gpf with --merge=local with the wording that the local gt done push is required. Constraints that stay: repo.maquilinux.org is the only endpoint in the shipped .repo, mql.conf, lib/common.sh, workflows and docs; nothing about nginx or turning off repo.glats.org is in this item. Report whether the gate verdict arrived.

- **2026-11-16T15:20:43.374890834-03:00** — `review`: User decision (2026-11-16) on signing-policy (ma-dln, already gate-verified): the key F073E9165315F765 (packages@glats.org) is being deleted from the user's own keyring by the user, so docs/signing-policy.md must stop mentioning it. Remove the sentence 'F073E9165315F765 (packages@glats.org) is not the official release key.' from the Legacy keys section, and anything in tests/signing-policy-doc.bats that expects it, keeping every other decision unchanged (new primary, subkey, both legacy keys D8B34636E6A25C8C and F2008A80753F302A, re-signing order, rotation, OPEN revocation of the legacy keys). Do not mention any other key. One small change with its bats check; the existing checks must still pass.

- **2026-11-16T15:30:43.937343884-03:00** — `review`: RETRACTION by the user's orchestrator (2026-11-16): ignore my previous reply about removing F073E9165315F765 from docs/signing-policy.md. The user withdrew that decision. Do NOT change docs/signing-policy.md or tests/signing-policy-doc.bats for this. If you already changed or reopened signing-policy because of it, leave the item as the gate verified it (branch gastown/ma-dln) and tell me exactly what you touched.

- **2026-11-16T16:25:18.630388641-03:00** — `approve signing-policy`: approved by the user with gastown/ma-dln

- **2026-11-16T17:10:32.512418796-03:00** — `unblock endpoint-switch`: Do for endpoint-switch (gastown/ma-gpf, gate verdict pass) exactly what you did for release-policy-doc: make it the current item, re-sling it DELIVER ONLY with --merge=local (put the existing commit on the assigned branch, run the gate, gt done; rewrite nothing) so the supervisor records the verdict while it is current. Then dispatch the other selected items in turn: buildroot-base-doc, spec-deps-parse and pull-queue-doc are selected and no worker is running for any of them. Report which polecats are working.

- **2026-11-16T18:48:28.579299456-03:00** — `approve release-policy-doc`: approved by the user with gastown/ma-6r8

- **2026-11-16T18:56:03.682910298-03:00** — `review`: Decision by the user on your two points of 20:13. (1) ma-ikq: choose option (a). The user reviewed and APPROVED gastown/ma-dln (docs/signing-policy.md and tests/signing-policy-doc.bats exactly as verified) and withdrew the F073 change. Dispatch the one-commit bead that restores both files byte for byte to gastown/ma-dln, with the gate. (2) The second point of that message did not reach the user: restate it in two lines with its options, and do not act on it until the user answers. Also: the worker agents changed. The OpenAI subscription hit its usage limit, so polecats now run claude-sonnet and witness/refinery/deacon run claude-haiku. endpoint-switch (gastown/ma-gpf, gate pass, already merged into base as 05d5af0) cannot be re-delivered as a non-empty branch: stop re-slinging it; the user will review and approve it by hand. Then continue with the selected items buildroot-base-doc, spec-deps-parse and pull-queue-doc, and report which polecat is actually working.

## Learnings (29)

- {"at": "2026-11-11T17:56:12.044278405-03:00", "item": "identity-reconcile", "text": "verified 3 branch(es); files: README.md, SPECS/maquilinux.spec, agent_docs/distro-identity.md, lib/arch.sh, lib/common.sh, tests/arch.bats, tests/common.bats, tests/identity-doc-consistency.bats, tests/spec-url.bats"}

- {"at": "2026-11-11T18:36:18.450310634-03:00", "item": "service-macros", "text": "verified 1 branch(es); files: SOURCES/macros.maquilinux-service, SPECS/maquilinux-macros.spec, tests/service-macros.bats"}

- {"at": "2026-11-11T18:49:35.470970865-03:00", "item": "roles-not-machines", "text": "verified 1 branch(es); files: .github/workflows/build-rpms-v2.yml, .github/workflows/build-rpms.yml, .github/workflows/publish-iso.yml, .github/workflows/publish-rootfs.yml, agent_docs/backup-flow.md, agent_docs/external-contributors.md, agent_docs/release-engineering.md, docs/agents/standalone-developer.md, lib/common.sh, lib/repo.sh, mql.conf, scripts/batch-sign-rpms.sh, scripts/setup-runner.sh, tests/lint-endpoints.bats, tests/repo-sync-target.bats"}

- {"at": "2026-11-11T19:01:22.004638866-03:00", "item": "ci-dedupe", "text": "verified 1 branch(es); files: .github/workflows/build-rpms-v2.yml, .github/workflows/build-rpms.yml, .github/workflows/publish-iso.yml, .github/workflows/publish-rootfs.yml, agent_docs/backup-flow.md, agent_docs/external-contributors.md, agent_docs/release-engineering.md, docs/agents/standalone-developer.md, lib/common.sh, lib/repo.sh, mql.conf, scripts/batch-sign-rpms.sh, scripts/setup-runner.sh, tests/ci-workflows.bats, tests/lint-endpoints.bats, tests/repo-sync-target.bats"}

- {"at": "2026-11-11T19:30:46.885365085-03:00", "item": "release-tags", "text": "verified 1 branch(es); files: .github/workflows/lint.yml, SPECS/createrepo_c.spec, SPECS/dracut.spec, SPECS/libisoburn.spec, SPECS/libisofs.spec, SPECS/mtools.spec, tests/lint-spec.bats"}

- {"at": "2026-11-11T19:39:52.349510037-03:00", "item": "evidence-manifest", "text": "verified 1 branch(es); files: docs/evidence-manifest.md, scripts/evidence-manifest.sh, tests/evidence-manifest.bats, tests/fixtures/evidence/artifact-a.bin, tests/fixtures/evidence/artifact-b.bin, tests/fixtures/evidence/bad-duplicate-check-id.json, tests/fixtures/evidence/bad-finished-before-started.json, tests/fixtures/evidence/bad-host.json, tests/fixtures/evidence/bad-missing-field.json, tests/fixtures/evidence/bad-result-mismatch.json, tests/fixtures/evidence/bad-role.json, tests/fixtures/evidence/bad-schema.json, tests/fixtures/evidence/bad-sha256.json, tests/fixtures/evidence/bad-unknown-key.json, tests/fixtures/evidence/valid.json"}

- {"at": "2026-11-11T22:58:58.099663078-03:00", "item": "ledger-bridge", "text": "verified 1 branch(es); files: docs/ledger-bridge.md, odd/roadmap.md, odd/tasks/cli-mvp.md, tests/ledger-bridge.bats"}

- {"at": "2026-11-12T12:33:17.703504265-03:00", "item": "service-migrate-specs", "text": "verified 1 branch(es); files: SPECS/dhcpcd.spec, SPECS/maquilinux-release.spec, SPECS/udev.spec, tests/service-migrate-specs.bats, tests/test_boot_packaging.py"}

- {"at": "2026-11-12T12:51:07.710828282-03:00", "item": "lint-spec-service", "text": "verified 1 branch(es); files: agent_docs/spec-conventions.md, lib/lint.sh, tests/lint-spec.bats"}

- {"at": "2026-11-12T13:07:14.689698196-03:00", "item": "image-service-config", "text": "verified 1 branch(es); files: docs/image-services.md, images/services/openrc.list, lib/image-services.sh, lib/iso.sh, mql, mql.conf, scripts/provision-rootfs.sh, tests/image-services.bats"}

- {"at": "2026-11-12T13:20:50.742513833-03:00", "item": "ci-dedupe", "text": "verified 1 branch(es); files: .github/workflows/build-rpms-v2.yml, .github/workflows/build-rpms.yml, odd/tasks/distro-quality-stack.md, tests/ci-workflows.bats"}

- {"at": "2026-11-12T13:40:57.749509396-03:00", "item": "evidence-manifest", "text": "verified 1 branch(es); files: docs/evidence-manifest.md, scripts/evidence-manifest.sh, tests/evidence-manifest.bats, tests/fixtures/evidence/artifact-a.bin, tests/fixtures/evidence/artifact-b.bin, tests/fixtures/evidence/bad-duplicate-check-id.json, tests/fixtures/evidence/bad-finished-before-started.json, tests/fixtures/evidence/bad-missing-field.json, tests/fixtures/evidence/bad-result-mismatch.json, tests/fixtures/evidence/bad-role.json, tests/fixtures/evidence/bad-schema.json, tests/fixtures/evidence/bad-sha256.json, tests/fixtures/evidence/bad-unknown-key.json, tests/fixtures/evidence/valid.json"}

- {"at": "2026-11-12T14:01:34.413355066-03:00", "item": "ca-bundle-image", "text": "verified 1 branch(es); files: SPECS/curl.spec, tests/ca-bundle.bats"}

- {"at": "2026-11-12T14:13:22.245190191-03:00", "item": "promotion-gate", "text": "verified 1 branch(es); files: docs/evidence-manifest.md, docs/promotion.md, scripts/promote.sh, tests/promote.bats"}

- {"at": "2026-11-12T14:40:53.894316875-03:00", "item": "arch-table", "text": "approved by the user on 2026-11-12; gate-verified branches: gastown/ma-dms"}

- {"at": "2026-11-12T15:09:50.005800086-03:00", "item": "arch-refactor-repo-vm", "text": "verified 1 branch(es); files: lib/build.sh, lib/repo.sh, lib/vm.sh, tests/arch-refactor-repo-vm.bats"}

- {"at": "2026-11-12T17:26:59.748554262-03:00", "item": "vm-harness-commit", "text": "verified 1 branch(es); files: docs/vm-probe.md, scripts/vm-probe.sh, tests/fixtures/serial/all-pass-crlf.log, tests/fixtures/serial/all-pass.log, tests/fixtures/serial/echoed.log, tests/fixtures/serial/failing-probe.log, tests/fixtures/serial/missing-code.log, tests/fixtures/serial/missing-probes.log, tests/fixtures/serial/truncated.log, tests/vm-probe.bats"}

- {"at": "2026-11-12T17:34:33.115045413-03:00", "item": "go-builder-design", "text": "verified 1 branch(es); files: docs/go-builder.md, tests/go-builder-doc.bats"}

- {"at": "2026-11-12T17:42:18.653615648-03:00", "item": "runner-model-doc", "text": "verified 1 branch(es); files: docs/runner-model.md, tests/runner-model-doc.bats"}

- {"at": "2026-11-12T19:06:43.623630582-03:00", "item": "arch-refactor-lint-audit", "text": "verified 1 branch(es); files: docs/go-builder.md, lib/arch.sh, lib/audit.sh, lib/lint.sh, scripts/acceptance-test.sh, tests/arch-refactor-lint-audit.bats, tests/arch.bats, tests/runner-model-doc.bats"}

- {"at": "2026-11-12T21:55:30.136838485-03:00", "item": "porting-doc", "text": "verified 1 branch(es); files: README.md, docs/PORTING.md, tests/fixtures/porting-doc/dead-path.md, tests/porting-doc.bats"}

- {"at": "2026-11-13T17:24:21.195297361-03:00", "item": "go-skeleton-gate", "text": "verified 1 branch(es); files: .github/workflows/build-rpms-v2.yml, .github/workflows/iso.yml, .github/workflows/merge-overlay.yml, .github/workflows/publish-iso.yml, .github/workflows/publish-rootfs.yml, agent_docs/mql-cli-reference.md, lib/ci.sh, mql, tests/ci-thin-workflows.bats, tests/ci-workflows.bats, tests/fixtures/ci-thin/foreign-run.yml, tests/fixtures/ci-thin/foreign-uses.yml, tests/fixtures/ci-thin/long-github-script.yml, tests/fixtures/ci-thin/multiline-run.yml, tests/fixtures/ci-thin/thin.yml, tests/fixtures/ci-thin/two-run-steps.yml"}

- {"at": "2026-11-14T23:19:55.298665469-03:00", "item": "builder-delivery-doc", "text": "verified 1 branch(es); files: docs/builder-delivery.md, tests/builder-delivery-doc.bats"}

- {"at": "2026-11-15T23:14:22.609024673-03:00", "item": "lint-spec-arch", "text": "verified 1 branch(es); files: agent_docs/spec-conventions.md, docs/PORTING.md, lib/lint.sh, tests/lint-spec-arch.bats"}

- {"at": "2026-11-15T23:28:58.724079388-03:00", "item": "signing-policy", "text": "verified 1 branch(es); files: docs/signing-policy.md, tests/signing-policy-doc.bats"}

- {"at": "2026-11-16T15:37:22.992606984-03:00", "item": "ci-thin-workflows", "text": "verified 3 branch(es); files: .github/workflows/build-rpms-v2.yml, .github/workflows/iso.yml, .github/workflows/publish-iso.yml, .github/workflows/publish-rootfs.yml, CONTRIBUTING.md, README.md, SOURCES/maquilinux.repo, SPECS/maquilinux-release.spec, agent_docs/backup-flow.md, agent_docs/mql-cli-reference.md, agent_docs/release-engineering.md, docs/agents/standalone-developer.md, docs/builder-delivery.md, docs/runner-model.md, docs/signing-policy.md, lib/ci.sh, lib/common.sh, mql, mql.conf, scripts/publish-rootfs.sh, scripts/server-update-index.sh, tests/ci-fork-guard.bats, tests/endpoint-switch.bats, tests/fixtures/ci-fork-guard/guarded.yml, tests/fixtures/ci-fork-guard/pull-request-target.yml, tests/fixtures/ci-fork-guard/unguarded.yml, tests/fixtures/ci-fork-guard/wrong-guard.yml, tests/identity-doc.bats, tests/signing-policy-doc.bats"}

- {"at": "2026-11-16T16:21:10.14506193-03:00", "item": "release-policy-doc", "text": "verified 1 branch(es); files: docs/release-policy.md, tests/release-policy-doc.bats"}

- {"at": "2026-11-16T16:25:18.630388641-03:00", "item": "signing-policy", "text": "approved by the user on 2026-11-16; gate-verified branches: gastown/ma-dln"}

- {"at": "2026-11-16T18:48:28.579299456-03:00", "item": "release-policy-doc", "text": "approved by the user on 2026-11-16; gate-verified branches: gastown/ma-6r8"}

## Branch state (staging.git)

### gastown/ma-gpf — endpoint-switch (MERGED into main)

`fix: switch public repository and download endpoints` — the actual endpoint switch; already in `main`.

### gastown/ma-412 — buildroot base proposal (item buildroot-base-doc, selected)

tip `7e671cd`; diff vs main:
```
docs/buildroot-base.md        | 169 ++++++++++++++++++++++++++++++++++++++++++
 tests/buildroot-base-doc.bats | 107 ++++++++++++++++++++++++++
 2 files changed, 276 insertions(+)
```

`docs/buildroot-base.md` content from `ma-412`:
```
# Buildroot base

This document is a **proposal** for the human to read and decide on. It
compares two ways to identify the base of a clean buildroot, so that the base
can replace the shared, mutable `MQL_ROOTFS` (`mql.conf` sets
`MQL_ROOTFS=/mnt/maquilinux`; `lib/common.sh` resolves it). It is a decision
document only: it changes no script, library, spec or workflow, and every
decision in it is **Undecided** until the human chooses.

It builds on [Go builder](go-builder.md), [Runner model](runner-model.md) and
[Builder delivery](builder-delivery.md) and does not contradict them. The
request and result that carry the base identity are to be defined by
build-contract-doc; this document only says what the base identity would be.

## Constraints

- **One mutable base today.** `MQL_ROOTFS` points at one directory on the
  builder. `lib/chroot.sh` mounts `$MQL_ROOTFS/base` as the read-only overlay
  lower, with a writable upper and work directory under `$MQL_ROOTFS/layers`.
  Anything promoted into that base (`mql chroot --promote`) changes every
  later build, and nothing records which base a given build saw.
- **Clean buildroot per build.** The target is an isolated overlay chroot with
  a read-only lower and a new, empty upper for each build, as the runner model
  assumes. The base must therefore be immutable while a build runs.
- **Base from the candidate repository only.** A clean base is composed only
  from packages of the candidate repository under test, never from the
  production repository or from whatever the host happens to hold.
- **Evidence.** The base identity must be recordable as an input in the
  evidence manifest ([Evidence manifest](evidence-manifest.md)): a name and a
  64-hex sha256. A base that cannot be reduced to such a digest cannot be
  proven.
- **Roles, not machines.** The builder role consumes the base; the base is
  never tied to a host name in a versioned file.
- **No numbers invented.** Sizes and timings are unmeasured here and are
  listed under OPEN in the Comparison section.

## Option (a): pinned base tarball

A minimal rootfs tarball is built once, composed only from packages of the
candidate repository, and identified by its sha256. A build request names the
tarball digest; the builder verifies the digest, unpacks the tarball into a
fresh read-only lower, and mounts a new upper over it.

- **Reproducibility.** The base digest in the build request is the sha256 of
  the tarball itself. Same digest, same bytes, same lower. This is the
  strongest form of identity, but it proves the bytes, not how they were made:
  to explain the tarball, the manifest of the job that composed it must also be
  kept (its inputs list the packages it was composed from). The tarball
  contents depend on unpacking being deterministic (ownership, modes, and
  timestamps are carried by the archive).
- **Bootstrap.** The very first tarball cannot come from a candidate
  repository that does not exist yet. It has to be seeded from the existing
  `MQL_ROOTFS` base or from the published rootfs, which makes the first digest
  a trust-on-first-use value that the human must accept explicitly.
- **Storage.** One tarball per base generation, plus the unpacked lower on the
  builder. The unpacked lower is shared by every build that names the same
  digest, so per-build cost is only the upper.
- **Overlay fit.** The unpacked tree is the overlay lower unchanged, matching
  the current `lib/chroot.sh` shape with an immutable, digest-named directory
  in place of the mutable `base`.
- **Evidence fit.** One input entry: the tarball name and its sha256.
- **Weakness.** Refreshing the base means composing and pinning a new tarball;
  a security update to one package re-issues the whole artifact.

## Option (b): locked NEVRA list

The base is a text list of exact name-epoch-version-release-architecture
entries, resolved from the candidate repository. For each build the builder
creates an empty lower, installs exactly those NEVRAs from the candidate
repository into it, and mounts a new upper over it.

- **Reproducibility.** The base digest in the build request would be the
  sha256 of the canonical, sorted lock list (and, to be strict, each entry
  should also carry the package's own sha256 so a re-signed or rebuilt RPM with
  the same NEVRA is detected). Same list and same repository content give the
  same package set, but the installed tree also depends on scriptlet behavior
  and install order, so byte-identity of the result is not guaranteed by the
  list alone; that is unmeasured and listed under OPEN.
- **Bootstrap.** The list can only be resolved against a candidate repository
  that already contains the base packages. The first build has no such
  repository, so the first list must be written from the packages that exist
  in the current base, and the repository must be seeded before it can resolve.
- **Storage.** The lock list is a few kilobytes of text; the cost moves to the
  candidate repository, which must retain every RPM a lock references for as
  long as the lock may be rebuilt. Each build installs the packages again
  unless the builder caches the resulting lower by list digest.
- **Overlay fit.** The lower is produced per build (or cached by digest) rather
  than unpacked from a single artifact, so the install step needs privileges
  the runner model already assigns to the overlay chroot.
- **Evidence fit.** One input entry for the list digest, plus the per-package
  hashes either in the list or as further inputs.
- **Weakness.** More moving parts at build start: a resolver, an installer and
  the repository must all be available and consistent.

## Comparison

| Aspect | (a) pinned base tarball | (b) locked NEVRA list |
|--------|-------------------------|-----------------------|
| Base digest in the build request | sha256 of the tarball | sha256 of the canonical lock list |
| Reproducibility | byte-identical lower for a digest; provenance needs the composing job's manifest | same package set; resulting tree not guaranteed byte-identical |
| Bootstrap | seeded from the current base, first digest trusted on first use | seeded from packages in the current base, repository must exist before resolving |
| Storage | one large artifact per generation plus the unpacked lower | small list; the candidate repository must retain every referenced RPM |
| Build start cost | verify and unpack | resolve and install, unless the lower is cached |
| Updating one package | re-issue the whole tarball | edit one list entry |
| Auditability | opaque until unpacked | a readable list in review |

OPEN, unmeasured: tarball size, unpack time, install time for the list, the
size of the retained repository history, and whether two installs of the same
list produce identical trees.

## Bootstrap

The first build has no candidate repository. Both options need the same
one-time step and differ in what it produces:

1. Take the package set of the current `MQL_ROOTFS` base as the seed. This is
   the only trust-on-first-use moment and the human must accept it.
2. For (a), compose the first tarball from the seed and record its sha256.
3. For (b), write the first lock list from the seed package set and record the
   list digest; the first candidate repository is then built from those
   packages so the list becomes resolvable.
4. From then on, each base generation is a normal build output whose manifest
   records its inputs, and the previous generation stays available for
   rollback.

Whichever option is chosen, the seed step is explicit, recorded in an evidence
manifest, and never repeated silently.

## Fork extension points

- **Another architecture.** Nothing in either option hard-codes a CPU. The
  base identity is per architecture, and the architecture facts come from
  `lib/arch.sh`, which `docs/PORTING.md` describes. A fork adds its row there
  and gets its own tarball digest or its own lock list; the repository
  directory per architecture is already part of the layout.
- **Another init system.** The base is a package set. A fork that uses a
  different init lists different packages in its tarball or lock list; the
  mechanism is unchanged. The team does not build or support the fork's base.
- **Multilib.** A base for a multilib architecture carries the partner
  architecture packages as extra entries; the partner is taken from the same
  table in `lib/arch.sh`.

## Decisions for the human

1. **Base identity.** Options: (a) pinned base tarball, (b) locked NEVRA list,
   or (a) as the artifact with (b) generated as its readable description.
   Recommendation: (b) with per-package hashes, because it can be reviewed and
   keeps storage small, unless install reproducibility measures poorly.
   **Undecided**.
2. **Seed trust.** Options: accept the current `MQL_ROOTFS` base as the
   trusted seed once, or rebuild the seed from the published rootfs and compare
   before accepting. Recommendation: rebuild and compare, then record the
   result in an evidence manifest. **Undecided**.
3. **Retention.** Options: keep every base generation, or keep a fixed number
   and the generations referenced by released builds. Recommendation: keep
   every referenced generation and any lock-referenced RPM until the human
   retires it. **Undecided**.
4. **Lower caching.** Options: rebuild the lower per build, or cache it by base
   digest. Recommendation: cache by digest once the choice in 1 is made and
   measured. **Undecided**.

## Out of scope

No script, library, spec, workflow or configuration is changed. This proposal
does not compose a tarball, write a lock list, seed a repository, change
`MQL_ROOTFS`, or define the build request and result contract, which is to be
defined by build-contract-doc. Sizes and timings are not measured here. The
text-only checks in `tests/buildroot-base-doc.bats` demonstrate document
structure and repository-path accuracy, not that either option works.
```

`tests/buildroot-base-doc.bats` content from `ma-412`:
```
#!/usr/bin/env bats
# Offline, text-only contract checks for the buildroot base proposal.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    DOC="$ROOT/docs/buildroot-base.md"
}

REQUIRED_HEADINGS=(
    "## Constraints"
    "## Option (a): pinned base tarball"
    "## Option (b): locked NEVRA list"
    "## Comparison"
    "## Bootstrap"
    "## Fork extension points"
    "## Decisions for the human"
    "## Out of scope"
)

@test "the buildroot base proposal document exists" {
    [ -f "$DOC" ]
}

@test "buildroot base has all eight exact headings in order" {
    local heading pos previous=0
    for heading in "${REQUIRED_HEADINGS[@]}"; do
        pos="$(grep -nxF "$heading" "$DOC" | head -1 | cut -d: -f1)"
        if [ -z "$pos" ] || [ "$pos" -le "$previous" ]; then
            echo "missing or out-of-order heading: $heading" >&2
            return 1
        fi
        previous="$pos"
    done
}

# Globs and proposed <placeholders> are not literal repository paths.
is_repo_path() {
    local token="$1"
    case "$token" in
        *[\*\?\[\]\<\>\$\{\}]*) return 1 ;;
    esac
    case "$token" in
        mql|mql.conf|lib/*|scripts/*|docs/*|agent_docs/*|.github/*|tests/*|SPECS/*|SOURCES/*|odd/*) return 0 ;;
        *) return 1 ;;
    esac
}

@test "every backticked buildroot base repository path exists" {
    [ -f "$DOC" ]
    local token missing=0
    while IFS= read -r token; do
        is_repo_path "$token" || continue
        if [ ! -e "$ROOT/$token" ]; then
            echo "cited but missing: $token" >&2
            missing=1
        fi
    done < <(grep -oE '`[^`]+`' "$DOC" | sed -e 's/^`//' -e 's/`$//')
    [ "$missing" -eq 0 ]
}

@test "buildroot base names both options" {
    grep -q 'pinned base tarball' "$DOC"
    grep -q 'locked NEVRA list' "$DOC"
}

@test "the comparison covers reproducibility, bootstrap and storage" {
    local section word
    section="$(sed -n '/^## Comparison$/,/^## Bootstrap$/p' "$DOC")"
    for word in reproducibility bootstrap storage; do
        printf '%s\n' "$section" | grep -qi "$word"
    done
}

@test "MQL_ROOTFS is named as the thing being replaced" {
    grep -q 'MQL_ROOTFS' "$DOC"
    grep -qiE 'replac[a-z]* .*MQL_ROOTFS|MQL_ROOTFS.* replac' "$DOC"
}

@test "at least three numbered decisions are each marked Undecided" {
    local section n u
    section="$(sed -n '/^## Decisions for the human$/,/^## Out of scope$/p' "$DOC")"
    n="$(printf '%s\n' "$section" | grep -cE '^[0-9]+\.')"
    u="$(printf '%s\n' "$section" | grep -cF '**Undecided**')"
    [ "$n" -ge 3 ]
    [ "$u" -ge "$n" ]
}

@test "no literal x86_64 outside a line that refers to lib/arch.sh" {
    local bad
    bad="$(grep -n 'x86_64' "$DOC" | grep -v 'lib/arch.sh' || true)"
    if [ -n "$bad" ]; then
        echo "arch-specific text: $bad" >&2
        return 1
    fi
}

@test "the buildroot base commit changes only the doc and its test" {
    local base changed
    base="$(git -C "$ROOT" merge-base HEAD origin/main 2>/dev/null)" || skip "no origin/main"
    changed="$(git -C "$ROOT" diff --name-only "$base" HEAD)"
    [ -z "$changed" ] && skip "no committed changes yet"
    changed="$(printf '%s\n' "$changed" | grep -vxE 'docs/buildroot-base.md|tests/buildroot-base-doc.bats' || true)"
    if [ -n "$changed" ]; then
        echo "unexpected changed paths: $changed" >&2
        return 1
    fi
}
```

### gastown/ma-62k — build queue pull proposal (item pull-queue-doc, selected)

tip `9777b8d`; diff vs main:
```
docs/build-queue.md        | 233 +++++++++++++++++++++++++++++++++++++++++++++
 tests/build-queue-doc.bats |  93 ++++++++++++++++++
 2 files changed, 326 insertions(+)
```

`docs/build-queue.md` content from `ma-62k`:
```
# Build queue

**PROPOSAL — for human decision, not an implemented queue.** It describes how
builders PULL build requests with no hub scheduler and no database, how
results are staged for the signer and then the publisher, and how this
survives a builder being powered off. It extends `docs/go-builder.md` and
builds on `docs/runner-model.md`, `docs/signing-policy.md` and
`docs/builder-delivery.md`. The campaign item is pull-queue-doc; beads own
execution and `odd/roadmap.md` keeps the specification and evidence.

## Constraints

- **No hub, no database.** Nothing central decides which builder runs which
  request. A builder looks at the queue and takes work itself (pull). Queue
  state is files, so it can be inspected and repaired with ordinary tools.
- **Roles, not machines.** The roles builder, signer and publisher come from
  runner-local configuration, never from versioned files (`docs/runner-model.md`,
  `docs/evidence-manifest.md`). The runner-local role config loader is the
  item go-role-config; it does not exist yet and this document only refers to
  it by that name. No host name or address is written here.
- **The builder never holds the signing key.** Only the signer role holds the
  release signing subkey (`docs/signing-policy.md`). The publisher never holds
  the key either; it holds publishing credentials only (`docs/runner-model.md`,
  `docs/builder-delivery.md`). Nothing in the queue may carry key material or
  credentials, and a request may not cause a builder to receive any.
- **Promotion stays where it is.** Promotion of testing to stable is done by
  `scripts/promote.sh` as specified in `docs/promotion.md`. The queue stages
  bytes for it and does not redesign it.
- **Request and result format is not defined here.** The request/result
  contract is to be defined by build-contract-doc. This document only assumes
  a request is a small immutable text record with a unique identifier, and a
  result is a set of files plus a status record.
- **Trust.** A request is an instruction to run code on a builder. Who may
  write one is therefore a security decision for each option below.
- **Unmeasured.** No sizes, timings, polling intervals or timeouts have been
  measured. Where a number is needed it is listed under OPEN, not guessed.

## Request and result lifecycle

The lifecycle is the same for all three options; only the storage differs.

1. **Submitted.** An authorised writer adds an immutable request with a unique
   identifier. A request is never edited afterwards; a change is a new request.
2. **Claimed.** A builder takes the request with an atomic operation that
   exactly one builder can win, and records its role-local identity and a
   start time in the claim. A claim is a lease, not ownership forever.
3. **Building.** The builder runs the build, as `mql build` does today, in the
   overlay chroot, and writes logs and outputs to a private work area.
4. **Built.** The builder publishes the finished outputs, logs and a status
   record to the results area in one step (write elsewhere, then rename or
   commit), so a reader never sees a partial result. The request is then
   marked finished.
5. **Staged for the signer.** The signer role pulls built results, verifies
   hashes against the status record, and holds them in signer staging. The
   signer signs manually, as today; the queue does not unlock or touch keys.
6. **Staged for the publisher.** The signer places signed bytes with hashes in
   publisher staging. The publisher pulls them, verifies the RPM signatures
   and hashes again, and only then uses `scripts/promote.sh` and the
   publication steps already described in `docs/builder-delivery.md`.
7. **Failed or abandoned.** A build that reports failure is recorded as failed
   with its log. A claim whose lease expires without a finished result is
   treated as abandoned and may be re-claimed (see Power-off and retry).

Each hand-off is a pull by the next role from the previous role's area, so a
role never needs write access to the area of the role after it, and no role
needs credentials belonging to another role.

## Option (a): git branch

Requests are files on a dedicated git branch of a repository; results are
files on a separate results branch or repository.

- **Who may write a request:** anyone who can push to the request branch.
  Branch protection or required review decides who that is. Because a request
  is an instruction, writers should be limited to maintainers, and a fork's
  requests should not run without a maintainer merging them.
- **Claim and atomicity:** a builder claims by pushing a commit that adds a
  claim file for the request. Git rejects a non-fast-forward push, so of two
  builders claiming concurrently one push fails and that builder backs off.
  This gives no double claim without a lock service.
- **Results and logs:** the builder pushes status and small logs to the results
  branch. Large binary outputs are a poor fit for git history; where they live
  is OPEN (see Decisions). History is an audit trail for free.
- **Hand-off:** the signer and publisher read the results branch and fetch
  outputs. Signed outputs and hashes are recorded by the signer on a staging
  branch the publisher reads. Each role needs only read access to the earlier
  branch and write access to its own.
- **Power-off and retry:** a claim commit carries the lease time. After a
  power-off the claim stays in history; a later builder sees the lease expired
  and pushes a new claim referencing the old one. The old partial work area is
  discarded.
- **Forks need:** a git remote they control, or a pull request path, plus
  their own role config. They can run their own queue without any central
  service.
- **Cost:** history grows with every claim and result; pruning is a policy
  question. Every poll is a fetch.

## Option (b): shared directory

Requests are files in a directory on a shared host that builders, signer and
publisher can all reach (for example over a network file system or ssh).

- **Who may write a request:** whoever has write permission to the incoming
  directory, controlled by file system permissions and groups.
- **Claim and atomicity:** a builder claims by an atomic rename of the request
  file from the incoming directory into a claimed directory. Rename within one
  file system is atomic, and only one rename of a given name can succeed. This
  is only reliable on a file system with atomic rename; some network file
  systems weaken this, and which one would be used is OPEN.
- **Results and logs:** the builder writes outputs and logs to a work area,
  then moves the complete directory into the results area in one rename. Large
  outputs are natural here.
- **Hand-off:** directories per stage (built, signer staging, publisher
  staging) with permissions so that the builder cannot write beyond built, and
  only the signer can write signer output. The builder never holds the signing
  key and has no access to the signer account.
- **Power-off and retry:** the claimed file stays in the claimed directory
  with a lease time. A recovery step moves expired claims back to incoming.
  A shared host that is itself powered off stops the whole queue; it is a
  single point of availability, though not a scheduler.
- **Forks need:** their own shared host or a local directory for a single
  machine. A fork without shared storage cannot use this option as is.
- **Cost:** simplest to inspect and repair; depends on one host and its file
  system semantics, and on every role trusting that host's permissions.

## Option (c): static HTTP index

Requests are listed in an index published over HTTP by a plain web server;
builders fetch the index and the request files. A static index is read-only
for builders by itself.

- **Who may write a request:** only whoever can update the files behind the
  web server. Writing is out of band (a maintainer's publish step), so this is
  the most restrictive writer model and the easiest to reason about.
- **Claim and atomicity:** a static server cannot do an atomic claim. Builders
  need a separate claim channel (for example a claim written through a second
  mechanism such as option (a) or (b)), or requests must be pre-assigned per
  builder. Without one, two builders can take the same request. This is the
  main weakness and the reason this option cannot stand alone.
- **Results and logs:** builders cannot write over a static index, so results
  go to a separate return channel. The index can list results once the
  maintainer or the signer ingests them.
- **Hand-off:** the signer pulls results from the return channel, then the
  publisher pulls from signer staging, as in the lifecycle. The index itself
  carries no secrets and can be public, so forks can read it.
- **Power-off and retry:** the index is stateless, so a builder restarting
  simply fetches it again; retry and lease handling live in the claim and
  return channels, not in the index.
- **Forks need:** to read the same public index, plus their own claim and
  return channel. Cheapest to follow, weakest to write.
- **Cost:** needs a web server and a second mechanism, so it is two systems.

## Comparison

| Aspect | (a) git branch | (b) shared directory | (c) static HTTP index |
|--------|----------------|----------------------|-----------------------|
| Writers | push access, reviewable | file permissions | out-of-band publisher only |
| Atomic claim | push rejection | rename | none by itself |
| Large outputs | poor in history | natural | needs return channel |
| Audit trail | built in | needs logging | needs logging |
| Single point | git remote | shared host | web server plus claim channel |
| Forks | own remote | need shared storage | read index, need channels |
| Extra service | git remote | file sharing | web server plus another |

No option is free of a shared piece. (a) and (b) can claim atomically on their
own; (c) cannot, but can be combined with either as the read-only advertisement
of requests. Measured performance is not available and is not claimed.

## Power-off and retry

The rule is that a request is never lost and never run twice to completion,
while a half-finished build is detected and retried.

- **Not lost:** a request is only removed or marked finished after a complete
  result exists. A power-off between claim and finish leaves the claim visible
  with its lease, so the work is still recorded.
- **Not run twice:** the claim is atomic in (a) and (b), and a finished
  request is never re-claimed. Where a builder died after finishing but before
  recording it, the result is detected by its status record and the request
  is marked finished instead of rebuilt.
- **Half-finished build detected:** outputs appear in the results area only
  by a single commit or rename after hash verification. A work area without
  that final step is by definition incomplete and is discarded, never
  published. The overlay chroot is reset with `mql chroot --reset` as in
  `agent_docs/chroot-lifecycle.md` before a retry, so leftover state cannot
  leak into the next attempt.
- **Retry:** an expired lease makes the request claimable again. The new
  claim records that it is a retry and refers to the previous claim. A
  request that fails repeatedly is parked for a human rather than retried
  forever; the retry count is OPEN.
- **Clocks:** leases depend on comparable clocks across roles. Skew handling
  is OPEN.
- **Signer and publisher power-off:** staging areas are plain files, so a
  signer or publisher that powers off resumes by re-listing its staging area
  and re-verifying hashes. Signing remains a manual act and is simply not done
  while the signer is off.

OPEN (unmeasured, not decided here): lease duration, polling interval, retry
limit, maximum output size, clock tolerance.

## Decisions for the human

1. **Where requests live.** Options: (a) git branch, (b) shared directory,
   (c) static HTTP index (only with a claim channel). Recommendation: (a),
   because it gives atomic claims, review of who may submit and an audit
   trail with no extra service, with outputs kept outside history.
   **Undecided**.
2. **Where large outputs and logs live.** Options: in the same store as the
   requests, or in a separate artifact area referenced by hash from the status
   record. Recommendation: a separate artifact area, with only status and
   hashes in the request store. **Undecided**.
3. **Who may submit requests, and fork handling.** Options: maintainers only,
   or maintainer-approved requests from forks. Recommendation: maintainers
   only at first, with forks running their own queue. **Undecided**.
4. **Lease and retry policy.** Options: fixed lease with a small retry limit
   then park for a human, or unlimited retry. Recommendation: fixed lease and
   a retry limit, with values chosen after measuring real build times, which
   are unmeasured today. **Undecided**.
5. **Hand-off between signer and publisher.** Options: signer pushes to a
   publisher staging area, or the publisher pulls from signer staging.
   Recommendation: the publisher pulls, so the signer needs no access to the
   publisher account. **Undecided**.

## Out of scope

This document changes no script, library, workflow, spec or host
configuration, and defines no request or result format (to be defined by
build-contract-doc). It does not implement the runner-local role config
loader (item go-role-config), signing, promotion, publication or any change
to `scripts/promote.sh` or `docs/promotion.md`. It does not choose lease
times or any other unmeasured value. The text-only checks in
`tests/build-queue-doc.bats` show document structure and path accuracy, not
that any queue works.
```

`tests/build-queue-doc.bats` content from `ma-62k`:
```
#!/usr/bin/env bats
# Offline, text-only contract checks for the build queue proposal.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    DOC="$ROOT/docs/build-queue.md"
}

REQUIRED_HEADINGS=(
    "## Constraints"
    "## Request and result lifecycle"
    "## Option (a): git branch"
    "## Option (b): shared directory"
    "## Option (c): static HTTP index"
    "## Comparison"
    "## Power-off and retry"
    "## Decisions for the human"
    "## Out of scope"
)

@test "the build queue proposal document exists" {
    [ -f "$DOC" ]
}

@test "build queue has all nine exact headings in order" {
    local heading pos previous=0
    for heading in "${REQUIRED_HEADINGS[@]}"; do
        pos="$(grep -nxF "$heading" "$DOC" | head -1 | cut -d: -f1)"
        if [ -z "$pos" ] || [ "$pos" -le "$previous" ]; then
            echo "missing or out-of-order heading: $heading" >&2
            return 1
        fi
        previous="$pos"
    done
}

is_repo_path() {
    local token="$1"
    case "$token" in
        *[\*\?\[\]\<\>\$\{\}]*) return 1 ;;
    esac
    case "$token" in
        mql|mql.conf|lib/*|scripts/*|docs/*|agent_docs/*|.github/*|tests/*|SPECS/*|SOURCES/*|odd/*) return 0 ;;
        *) return 1 ;;
    esac
}

@test "every backticked build queue repository path exists" {
    [ -f "$DOC" ]
    local token missing=0
    while IFS= read -r token; do
        is_repo_path "$token" || continue
        if [ ! -e "$ROOT/$token" ]; then
            echo "cited but missing: $token" >&2
            missing=1
        fi
    done < <(grep -oE '`[^`]+`' "$DOC" | sed -e 's/^`//' -e 's/`$//')
    [ "$missing" -eq 0 ]
}

@test "build queue names the three options and the three roles" {
    local token
    for token in 'git branch' 'shared directory' 'static HTTP index' builder signer publisher; do
        grep -qiF "$token" "$DOC"
    done
}

@test "build queue states the builder never holds the signing key" {
    grep -qiE 'builder never holds the signing key' "$DOC"
}

@test "build queue has at least three numbered decisions, each Undecided" {
    local section n u
    section="$(sed -n '/^## Decisions for the human$/,/^## Out of scope$/p' "$DOC")"
    n="$(printf '%s\n' "$section" | grep -cE '^[0-9]+\.')"
    u="$(printf '%s\n' "$section" | grep -cF '**Undecided**')"
    [ "$n" -ge 3 ]
    [ "$u" -ge "$n" ]
}

@test "build queue names no .lan host and no IP address" {
    [ -f "$DOC" ]
    ! grep -qE '[A-Za-z0-9-]+\.lan([^A-Za-z0-9]|$)' "$DOC"
    ! grep -qE '[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}' "$DOC"
}

@test "the build queue commit changes only the doc and its test" {
    local base changed
    base="$(git -C "$ROOT" merge-base HEAD origin/main 2>/dev/null)" || skip "no origin/main"
    changed="$(git -C "$ROOT" diff --name-only "$base" HEAD)"
    [ -z "$changed" ] && skip "nothing committed yet"
    [ "$changed" = "$(printf 'docs/build-queue.md\ntests/build-queue-doc.bats')" ]
}
```

### gastown/ma-684 — JSON evidence manifest (item evidence-manifest, done — likely superseded by merged ma-1ko)

tip `57c3f2a`; diff vs main:
```
docs/evidence-manifest.md                          | 129 +++++
 scripts/evidence-manifest.sh                       | 603 +++++++++++++++++++++
 tests/evidence-manifest.bats                       | 187 +++++++
 tests/fixtures/evidence/artifact-a.bin             |   1 +
 tests/fixtures/evidence/artifact-b.bin             |   1 +
 .../fixtures/evidence/bad-duplicate-check-id.json  |  25 +
 .../evidence/bad-finished-before-started.json      |  20 +
 tests/fixtures/evidence/bad-host.json              |  20 +
 tests/fixtures/evidence/bad-missing-field.json     |  19 +
 tests/fixtures/evidence/bad-result-mismatch.json   |  25 +
 tests/fixtures/evidence/bad-role.json              |  20 +
 tests/fixtures/evidence/bad-schema.json            |  20 +
 tests/fixtures/evidence/bad-sha256.json            |  26 +
 tests/fixtures/evidence/bad-unknown-key.json       |  21 +
 tests/fixtures/evidence/valid.json                 |  37 ++
 15 files changed, 1154 insertions(+)
```

### gastown/ma-dbu — ci-thin workflows (item ci-thin-workflows, done — likely superseded)

tip `b35a8b4`; diff vs main:
```
.github/workflows/build-rpms-v2.yml             |  390 +-------
 .github/workflows/iso.yml                       |  137 +--
 .github/workflows/merge-overlay.yml             |  176 +---
 .github/workflows/publish-iso.yml               |  203 +---
 .github/workflows/publish-rootfs.yml            |  231 +----
 AGENTS.md                                       |    4 +-
 agent_docs/mql-cli-reference.md                 |   27 +
 docs/ci-thin-workflows.md                       |  122 +++
 lib/ci.sh                                       | 1123 +++++++++++++++++++++++
 lib/ci_github.sh                                |  153 +++
 lib/ci_thin.sh                                  |  356 +++++++
 lib/lint.sh                                     |    6 +-
 mql                                             |   21 +
 mql.conf                                        |    4 +
 tests/ci-entrypoints.bats                       |  166 ++++
 tests/ci-thin-workflows.bats                    |  143 +++
 tests/fixtures/ci-thin/fat-assign.yml           |   19 +
 tests/fixtures/ci-thin/fat-heredoc.yml          |   21 +
 tests/fixtures/ci-thin/fat-keyword.yml          |   21 +
 tests/fixtures/ci-thin/fat-multi-command.yml    |   20 +
 tests/fixtures/ci-thin/fat-operator.yml         |   19 +
 tests/fixtures/ci-thin/fat-pipe.yml             |   19 +
 tests/fixtures/ci-thin/fat-tool.yml             |   18 +
 tests/fixtures/ci-thin/fat-two-steps.yml        |   21 +
 tests/fixtures/ci-thin/fat-uses.yml             |   21 +
 tests/fixtures/ci-thin/hosted-out-of-scope.yml  |   22 +
 tests/fixtures/ci-thin/thin-continuation-ok.yml |   21 +
 tests/fixtures/ci-thin/thin-ok.yml              |   27 +
 tests/fixtures/ci-thin/thin-script-ok.yml       |   20 +
 29 files changed, 2489 insertions(+), 1042 deletions(-)
```

## Items summary

- 25 done, 52 proposed, 1 blocked, 3 selected.

Non-done items:
- `proposed` `legacy-split-run`: Run the L42 disposable transition and the R1 requalification on a trusted host
- `proposed` `signed-e2e-run`: Trusted run of the signed install E2E (positive, altered, unsigned, untrusted key) in a VM
- `blocked` `endpoint-switch`: Switch the shipped .repo file, docs and mql defaults to repo/download.maquilinux.org (T17 
- `proposed` `oci-build-script`: Add a script that composes a minimal OCI image from the candidate repo, with a manifest an
- `proposed` `oci-publish-run`: Trusted build, run test and registry push of the OCI base
- `proposed` `installer-plan`: Write a terminal installer that produces a disk plan (partition, filesystem, bootloader) a
- `proposed` `bootloader-config`: Generate GRUB config for BIOS and UEFI from the arch table, with bats tests
- `proposed` `r2-install-run`: Trusted VM install, reboot, upgrade and recovery drill, then the selected bare-metal profi
- `proposed` `support-matrix`: Write the support matrix doc (F06): official targets, firmware and tiers, with fork tiers 
- `proposed` `packager-guide`: Write a contributor and packager guide (download, verify, build, lint, PR) without release
- `proposed` `landing-page`: Add a static maquilinux.org page source listing artifacts, checksums, fingerprint and veri
- `proposed` `desktop-foundation`: Add specs for dbus, the seat/session stack, PAM, polkit and networking (T7), after the sta
- `proposed` `desktop-select`: Decide the desktop and graphics stack (T8/T9) and break them into spec items
- `proposed` `go-static-cross-build`: Add a bats test that builds the binary with -trimpath for linux/amd64 and linux/arm64 with
- `proposed` `go-manifest-port`: Port evidence-manifest write/validate/verify to internal/manifest with table-driven go tes
- `proposed` `go-manifest-cutover`: Switch scripts/promote.sh and the evidence-manifest entry point to the Go binary, keeping 
- `proposed` `go-arch-port`: Port lib/arch.sh to internal/arch (triplet, multilib partner, qemu binary) with go tests a
- `proposed` `go-lint-port`: Port lint spec/fhs/docs/endpoints rules to internal/lint using internal/arch for triplet r
- `proposed` `go-build-plan`: Add internal/plan that turns a build request (spec, arch, roles) into an ordered plan of m
- `proposed` `build-path-baseline-tests`: Add bats tests for the current bash build path (lib/build.sh, scripts/build-spec.sh, scrip
- `proposed` `build-contract-doc`: Write docs/build-contract.md and JSON fixtures (tests/fixtures/build/) for the build reque
- `selected` `buildroot-base-doc`: Write docs/buildroot-base.md comparing how a clean buildroot's base is identified: (a) a m
- `proposed` `go-build-contract`: Add internal/contract with Go types and validation for the build request and result, with 
- `proposed` `build-manifest-binding`: Extend the evidence manifest (backward compatible) so a build result records, for each RPM
- `selected` `spec-deps-parse`: Add internal/specdeps that extracts Name, subpackage names, Provides and BuildRequires per
- `proposed` `build-order-graph`: Add internal/order that computes a topological build order from specdeps with cycle detect
- `proposed` `audit-chain-replace`: Make lib/audit.sh take its build order from the computed order (binary subcommand, or a ge
- `proposed` `clean-buildroot-plan`: Add internal/buildroot that turns a validated request plus resolved BuildRequires into a p
- `proposed` `go-exec-boundary`: Add a test (go test or bats) that fails if os/exec, syscall mount calls or the names rpmbu
- `proposed` `userns-overlay-probe`: Add scripts/probe-userns.sh that checks kernel >= 5.11, unprivileged user namespaces enabl
- `proposed` `userns-probe-run`: Trusted run of scripts/probe-userns.sh on thinkcentre.lan (and rog), with the evidence man
- `proposed` `priv-helper`: Add a narrow privileged helper script (fixed verbs: overlay-mount, bind-mount, umount, onl
- `proposed` `userns-executor`: Add an executor backend that runs plan steps inside a user namespace (stdlib syscall.SysPr
- `proposed` `native-arch-guard`: Make the planner refuse requests whose arch is neither the host's native arch nor its mult
- `proposed` `go-role-config`: Add internal/role that loads runner-local role config (builder, signer, publisher) from a 
- `selected` `pull-queue-doc`: Write docs/build-queue.md: how builders pull requests without a hub or database (options: 
- `proposed` `backup-verify`: Add 'mql backup verify <archive>' in lib/backup.sh: xz -t, tar entry count against the cou
- `proposed` `backup-create-strict`: Rewrite backup_create so it never swallows errors: drop 2>/dev/null, use set -o pipefail, 
- `proposed` `backup-destination-guard`: Take the backup destination from runner-local config (not a versioned file, not a $HOME de
- `proposed` `backup-priv-verbs`: Add fixed backup-create and backup-verify verbs to the narrow privileged helper (decision 
- `proposed` `backup-restore-safe`: Make backup_restore verify the archive first and refuse on failure; extract into a new sib
- `proposed` `build-backup-gate`: Wrap every spec build (lib/build.sh 'mql build' and the build job in lib/ci.sh) in a pre-b
- `proposed` `backup-no-delete-guard`: Add a bats guard that no build, ci or promote code path (lib/build.sh, lib/ci.sh, lib/chro
- `proposed` `backup-trusted-run`: Trusted run on thinkcentre.lan: choose and mount the backup destination disk, install the 
- `proposed` `sign-key-fingerprint`: Make scripts/batch-sign-rpms.sh select the signing key by full fingerprint from runner-loc
- `proposed` `repo-sig-audit`: Add scripts/verify-repo-signatures.sh that walks a repository tree and prints, per RPM, th
- `proposed` `sign-dry-run`: Add --dry-run to batch-sign-rpms.sh: list every RPM it would sign with its current signer 
- `proposed` `release-pubkey-import`: Trusted step by the user: add the exported public key (~/RPM-GPG-KEY-maquilinux on rog) to
- `proposed` `release-pkg-multikey`: Make maquilinux-release ship the new public key plus the kept legacy key(s) in /etc/pki/rp
- `proposed` `resign-procedure-doc`: Write docs/resign-procedure.md: the ordered re-signing procedure (strip-primary on rog fir
- `proposed` `key-trust-migration-doc`: Write docs/key-migration.md for users: how existing installs get the new key (upgrade maqu
- `proposed` `resign-trusted-run`: Trusted run by the user on rog: strip-primary, dry-run review, re-sign the 238 RPMs, verif
- `proposed` `backup-strategy-doc`: Rewrite agent_docs/backup-flow.md for strategy C: a reflink base snapshot before and after
- `proposed` `base-snapshot-verify`: Add 'mql backup snapshot verify <name>' in a new lib/base-snapshot.sh: compare a snapshot 
- `proposed` `base-snapshot-create`: Add 'mql backup snapshot create <tag>' in lib/base-snapshot.sh: cp -a --reflink=always of 
- `proposed` `base-snapshot-space-report`: Add 'mql backup snapshot list' (read-only): lists snapshots with tag, time and verify stat

