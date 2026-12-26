# Runner model

This document is a **proposal** for the human to read and decide on. It
describes who runs the Maqui Linux build, with which privileges and on which
hosts: the builder, the signer, the publisher and the qualifier. It proposes a
set of runner options, a privilege model for each build step, and a clear
separation between the roles that build and the roles that hold keys or
credentials. It is a decision document only: it changes no workflow, script or
configuration, and it names no machine in a versioned file.

It is the companion to [Go builder](go-builder.md), and it keeps the same
CI-neutral contract: the same command behaves identically whether it is run by
hand on the builder host, inside a GitHub self-hosted runner, or in any other
CI.

## Constraints

The facts below are fixed inputs; the rest of this document proposes how to
work within them.

- **Two machines, manual triggers for now.** `thinkcentre.lan` (KVM, 4 cores)
  is the builder and the CLI/console qualifier, and it is **not always on**.
  `rog` (KVM, 8 cores) is the future desktop qualifier. Both are triggered
  manually today; the same roles are meant to back future CI, so the model
  must not bake in a manual-only assumption.
- **One part-time maintainer.** There is no team to watch jobs. The swarm must
  **stop cleanly at shutdown** and **resume at boot**, and any runner must come
  up without a human at the console. GitHub is the forge for now.
- **Roles, not machines.** The roles `builder`, `signer`, `publisher` and
  `qualifier` come from runner-local config (see `lib/common.sh` and
  [Evidence manifest](evidence-manifest.md) "Roles, not machines"), never from
  versioned files. In particular the **signer** and the **publisher** must stay
  **off the build runner**.
- **Almost everything runs on the self-hosted runner today.** Every workflow
  except `lint.yml` runs on `[self-hosted, maquilinux]` (`.github/workflows/*.yml`).
  `scripts/setup-runner.sh` and `scripts/start-runner.sh` exist, and the old
  runner is recorded in a restart loop (see `odd/tasks/cli-mvp.md`, task T9).
- **The build needs privileged mounts.** `lib/chroot.sh` mounts overlayfs,
  proc, devpts, sysfs, tmpfs and bind mounts through `sudo`. `scripts/vm-probe.sh`
  needs `/dev/kvm`. `odd/tasks/cli-mvp.md` (L19) records that
  `unshare --user --map-root-user true` works on the host, so rootless user
  namespaces are available in principle.
- **Consistency with the Go builder.** The Go builder proposal
  (`docs/go-builder.md`) promises one transportable command. This document must
  describe a runner model that keeps that promise: the same command by hand or
  in any CI, never depending on `GITHUB_*` variables.

## Runner options

There are three ways to run the build. Each is assessed on setup cost, ongoing
cost, risk, behavior when the laptop is off, dependence on GitHub, and how it
starts and stops with the machine.

### (a) GitHub self-hosted runner on `thinkcentre.lan` as a thin caller

The existing `[self-hosted, maquilinux]` runner stays, but the workflow is
reduced to a thin caller of `mql` / the future Go binary. All real work happens
in the one binary; the runner only checks out the repository and invokes it.

- **Setup cost**: low — `scripts/setup-runner.sh` and `scripts/start-runner.sh`
  already exist, though the old runner is in a restart loop (`odd/tasks/cli-mvp.md`
  T9) and must be recovered or re-registered.
- **Ongoing cost**: a GitHub Actions runner that must stay registered and
  reachable; a systemd user service keeps it alive across reboots.
- **Risk**: the runner is a full remote-code-execution surface for anything
  that can push to the repository, which is why fork builds must be gated (see
  Decisions for the human).
- **Laptop off**: no jobs run; queued jobs simply wait, which is acceptable
  for a part-time maintainer who triggers builds manually.
- **Dependence on GitHub**: high — the runner only exists to serve GitHub.
- **Starts/stops with the machine**: managed by a user service (or a timer)
  that stops the runner cleanly at shutdown and restarts it at boot.

### (b) The builder run directly, without GitHub

The builder runs `mql` / the future binary by hand, from a systemd unit or
timer, or over `ssh` from any CI. The runner never enters the picture.

- **Setup cost**: very low — no GitHub runner registration, no listener; only
  the binary and a service/timer file.
- **Ongoing cost**: the maintainer owns a small amount of local orchestration
  (a unit or a crontab-like timer), or a thin CI elsewhere `ssh`es in.
- **Risk**: lowest of the three — no public-facing RCE surface, and no
  dependence on a vendor's runner software.
- **Laptop off**: a timer misses its window and the build runs next boot; over
  `ssh` the caller simply fails and can retry. The swarm still stops and
  resumes cleanly because the unit is part of the same boot/shutdown ordering.
- **Dependence on GitHub**: none for the build itself (GitHub remains the
  forge, not the executor).
- **Starts/stops with the machine**: a `systemd` unit or timer gives the
  cleanest stop-at-shutdown / start-at-boot behavior.

### (c) A later Forgejo or Woodpecker runner

If the forge moves off GitHub later, the same thin-caller shape is reused with
a Forgejo or Woodpecker runner in place of the GitHub one.

- **Setup cost**: deferred — nothing to do today, but the thin-caller contract
  means the runner swap is a small change, not a rewrite.
- **Ongoing cost**: a second runner software stack to run and keep registered.
- **Risk**: same RCE surface as (a), governed by the same fork-build gating.
- **Laptop off**: same as (a); jobs wait.
- **Dependence on GitHub**: none — this is the escape hatch from GitHub.
- **Starts/stops with the machine**: same user-service pattern as (a).

## Privileges per step

Each build step needs specific privileges. The table lists what each step needs
and why, so a privilege decision can be made per step rather than granting
blanket root.

| Step | What it needs | Why |
|------|---------------|-----|
| Fetch sources | network egress, write access to `packages/<source>/sources/` | download and cache source tarballs; no privilege escalation |
| `rpmbuild` in the overlay chroot | overlayfs and bind mounts: `CAP_SYS_ADMIN` in the initial namespace, **or** a user namespace on a kernel >= 5.11 for unprivileged overlayfs; also the ability to create device nodes and root-owned files inside packages | `lib/chroot.sh` mounts overlay, proc, devpts, sysfs, tmpfs and bind mounts; `rpmbuild` installs files that are root-owned and may create device nodes, which `mknod` and ownership changes require |
| `createrepo_c` | write access to the repository directory | regenerate repository metadata for the built RPMs |
| Image composition (ISO, rootfs, OCI) | read access to the overlay/base plus write access to the output image | assemble `squashfs`/ISO/OCI layers; no mount privilege strictly required beyond what the chroot already uses |
| Qualify | `/dev/kvm` access (`scripts/vm-probe.sh`) | boot the image under QEMU with KVM acceleration to run the probe |
| Sign | the signing key, **signer role only** | sign the built RPMs and images with the project signing key |
| Publish | the publishing credentials, **publisher role only** | push the signed artifacts to the public repository |

## Privilege options

Three ways to grant the privileges above, with their cost and risk.

### A narrow sudoers helper with a fixed command list

A sudoers entry that allows the runner user to run exactly the mount/umount
and chroot commands the build needs — nothing else.

- **Cost**: low to set up, but the list must stay current as `lib/chroot.sh`
  changes.
- **Risk**: a typo in the list widens to arbitrary `sudo`; the helper must
  match fixed arguments, never `ALL`.

### Rootless user namespaces

Run the whole build in a user namespace (the host already proves
`unshare --user --map-root-user true` works).

- **What breaks**: file ownership in RPM payloads (a file owned by root inside
  the namespace maps to the invoking user outside), device nodes, and `mknod`
  — packages that ship a device node or a setuid root file cannot be built
  faithfully.
- **What helps**: overlayfs becomes unprivileged on kernel >= 5.11, removing
  the need for `CAP_SYS_ADMIN`; the build is genuinely unprivileged.
- **Cost**: medium — the breakages above need careful handling or acceptance.
- **Risk**: low privilege-wise, but subtle ownership corruption is a real
  foot-gun for a distro that ships device nodes.

### A VM per build

Run each build inside a disposable VM (the same KVM hardware already used for
qualification).

- **Cost**: highest — a VM image to maintain and per-build boot time.
- **Risk**: lowest — the host is fully isolated from a compromised build.

## Separation of roles

The signer and the publisher never run on the build runner.

- **Why**: the build runner executes arbitrary repository code (including, if
  enabled, pull-request code). If the signing key or publishing credentials
  lived on the same host, a single compromised build could sign or ship
  anything. Keeping the key and the credentials off the build runner bounds the
  blast radius of a bad build to "built something wrong", never "signed it" or
  "published it".
- **How keys and credentials stay out of build jobs**: the signing key lives
  only on the signer, and the publishing credentials only on the publisher,
  as runner-local config (see `lib/common.sh` and the "Roles, not machines"
  rule in `docs/evidence-manifest.md`). Build jobs and pull-request builds are
  never given the key material or the credentials — not via secrets, not via
  environment, not via the repository.

## Decisions for the human

Each item lists its options and a recommendation; decisions are recorded below
when the human chooses. No runner is registered on `rog`.

1. **Runner option.** Options: (a) GitHub self-hosted runner as a thin caller,
   (b) the builder run directly by hand/`systemd`/`ssh`, (c) a later Forgejo or
   Woodpecker runner. Recommendation: (b) for the build itself, with (a) kept
   only for the things that genuinely need GitHub, because (b) has the lowest
   risk and the cleanest stop/start. **Decided by the user on 2026-11-14:**
   (b) build directly on the build host, with GitHub only where needed.
2. **Privilege option.** Options: a narrow sudoers helper, rootless user
   namespaces, or a VM per build. Recommendation: the narrow sudoers helper for
   now, because rootless namespaces corrupt ownership in RPM payloads and a VM
   per build is the most to maintain for one part-time maintainer.
   **Undecided.**
3. **Whether pull requests from forks may run on the self-hosted runner at
   all.** Options: never (forks are lint-only, matching today's `lint.yml`), or
   yes with a review gate. Recommendation: never — a self-hosted runner is a
   public RCE surface, and fork code must not reach it.
   **Decided by the user on 2026-11-14:** never; forks are lint-only.
4. **Where the signer runs.** Options: on `rog`, on a dedicated always-off
   host, or on the maintainer's own machine. Recommendation: a dedicated host
   (or `rog` if it is not the build runner), kept off the build runner.
   **Undecided.**
5. **Where the publisher runs.** Options: on the signer host, on a separate
   host, or via GitHub with scoped credentials. Recommendation: a separate
   publisher host that only ever holds publishing credentials, never the
   signing key. **Undecided.**
6. **Whether to recover the old runner (cli-mvp T9) or register a new one.**
   Options: recover the existing runner, or register a fresh one. Recommendation:
   recover only if the old runner's registration can be confirmed safely;
   otherwise register a new runner with a clean, known configuration.
   **Undecided.**

## Out of scope

- **Implementation** — this document proposes; it writes no workflow, script or
  config.
- **The Go code** — the Go builder itself is proposed separately in
  `docs/go-builder.md`.
- **Delivery of the binary to hosts** — packaging the binary into an RPM and
  distributing it to the builder host and runners is a separate effort.
