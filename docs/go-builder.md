# Go builder

This document is a **proposal** for the human to read and decide on. It
describes replacing the growing bash builder — `mql`, `lib/*.sh`,
`scripts/*.sh`, roughly 7000 lines, of which `scripts/evidence-manifest.sh`
alone is over 600 — with one static Go binary. It proposes a layout, a
CI-neutral contract, an order in which to port, and how the Go tool coexists
with the bash `mql` during the transition.

The first implementation provides static spec metadata in
`internal/specinventory`, internal dependency edges in `internal/specgraph`,
and legacy/package path resolution in `internal/pkgfs`, exposed through
`cmd/maqui-build`. The final binary name, Go version floor, coexistence model
and gate integration remain open; the other paths under `cmd/` and `internal/`
are still proposed.

## Goals and non-goals

### Goals

- Replace the bash builder with **one static Go binary** compiled with the
  standard library only, `CGO_ENABLED=0`, so it runs on the builder host, in a
  GitHub self-hosted runner, or in any other CI without a Go runtime or network.
- Keep the CLI **transportable**: the same command behaves identically when run
  by hand on the builder host, inside a GitHub runner, or in any other CI, and
  never depends on `GITHUB_*` variables or on GitHub-specific tooling.
- Make the core logic **testable with `go test`**, with plans represented as
  data so ordering, manifest writing, linting and the architecture table can be
  exercised without root and without an external tool.
- Preserve the existing **exit-code and stream contract** (0 / 1 / 2, JSON on
  stdout, diagnostics on stderr) so scripts and the promotion gate keep working.

### Non-goals

- Not a rewrite of the runner model or its privileges (a separate item,
  `runner-model-doc`).
- Not delivery of the binary to hosts (packaging and rollout are separate).
- Not a new package manager, build system, or replacement for `rpmbuild`.
- Not the remaining Go port described here; only the initial static inventory, graph and package path resolver exist.

## Module layout

The proposal splits the binary into one entry point plus five remaining
internal packages, each owning one seam of the current bash code. The current
implementation already covers `internal/specinventory`, `internal/specgraph`,
`internal/pkgfs` and `cmd/maqui-build`; the packages below are still proposed
and each is small and testable in isolation.

| Proposed package | Owns | Replaces today |
|------------------|------|----------------|
| `cmd/<name>` (proposed) | CLI entry point, subcommand dispatch, config loading (`mql.conf` then `mql.local`, environment wins), help and usage | the `mql` dispatcher |
| `internal/arch` (proposed) | the architecture table and its getters (triplet, multilib partner, repo dir, QEMU binary, firmware, library directory, dynamic linker), plus the `MQL_ARCH_EXTRA_ROWS` extension hook | `lib/arch.sh` |
| `internal/manifest` (proposed) | the evidence-manifest schema, writer, validator and verifier (`init` / `add-input` / `add-artifact` / `add-check` / `finalize` / `validate` / `verify`) | `scripts/evidence-manifest.sh` |
| `internal/lint` (proposed) | the policy lints: FHS, spec conventions, docs paths, endpoint portability | `lib/lint.sh` |
| `internal/role` (proposed) | runner-local role resolution (`builder`, `signer`, `publisher`, `qualifier`) and role-specific config read from `mql.local` / `mql.conf` (for example `MQL_PUBLISHER_HOST`, `MQL_REPO_SYNC_PATH`) | the config-loading and `get_repo_sync_target` logic in `mql` and `lib/common.sh` |
| `internal/plan` (proposed) | the build plan: spec dependency ordering and the per-spec build list, expressed as data | `scripts/build-chain.sh` |

Everything that stays an external command — `rpmbuild`, `createrepo_c`,
`mount`/overlay, `chroot`, `qemu`, `gpg` — is deliberately **not** a Go package
(see External command boundary). The remaining bash files that do not yet have
a Go home (`lib/chroot.sh`, `lib/audit.sh`, `lib/build.sh`, `lib/iso.sh`,
`lib/vm.sh`, `lib/backup.sh`, `lib/repo.sh`, `scripts/vm-probe.sh`,
`scripts/promote.sh`, `scripts/publish-rootfs.sh`, `scripts/batch-sign-rpms.sh`)
are ported last and in the order given in Port order.

## Build rules

The binary is built with the following rules, which are the same whether the
build runs on a workstation or in CI:

- **Standard library only**: the `go.mod` carries no `require` lines, and no
  third-party module is imported. This keeps the build reproducible and lets
  the gate run with `GOPROXY=off`.
- **`CGO_ENABLED=0`**: no cgo, so the binary is statically linked and needs no
  libc on the target host.
- **`-trimpath`**: strip local filesystem paths from the binary for
  reproducible output.
- **Reproducible builds**: fixed flags and no embedded timestamps or machine
  names; two builds of the same revision produce identical bytes.
- **Two targets**: `linux/amd64` (the builder host and runners) and
  `linux/arm64` (cross-compiled for other hosts). Both compile from the same
  tree with the same rules.

No `GITHUB_*` variable, no `actions/` helper and no network is used to build.

## CI-neutral contract

The binary keeps the exact contract the current scripts already observe, so a
caller cannot tell whether it is talking to bash or to Go.

- **Subcommands** mirror the current `mql` surface (`build`, `install`, `lint`,
  `chroot`, `repo`, `release`, `test`, `audit`, `status`, `config`, and the
  standalone tools `evidence-manifest`, `promote`, `vm-probe`, `build-chain`).
- **Exit codes** are unchanged: `0` success, `1` check or validation failed,
  `2` usage error — the same convention `scripts/evidence-manifest.sh`,
  `scripts/promote.sh` and `scripts/vm-probe.sh` already document.
- **Streams** are unchanged: machine-readable output is JSON on stdout,
  diagnostics and progress go to stderr.
- **Roles** (`builder`, `signer`, `publisher`, `qualifier`) come from
  runner-local config (`mql.local` / `mql.conf`), exactly as the evidence
  manifest already names a role and never a host.
- **No `GITHUB_*` variables** are read or written. The binary never imports or
  detects a CI vendor.
- **One command, everywhere**: `go-builder lint spec` runs identically by hand
  on the builder host, inside a GitHub self-hosted runner, or in any other CI,
  because every input is a flag, a file, or runner-local config.

## External command boundary

A handful of programs are not reimplemented and never will be. They stay
external commands invoked through a single **executor interface**:

- `rpmbuild` — package building;
- `createrepo_c` — repository metadata;
- `mount` / `umount` and overlayfs — the chroot overlay;
- `chroot` — running commands inside the overlay;
- `qemu` — VM boot probing;
- `gpg` — signing.

The executor interface is the only place these are called, so tests can
substitute a fake (as `scripts/vm-probe.sh` already does with a fake `qemu` on
`PATH`). Plans and manifests are **data**, not shell: the architecture table,
the build plan, the lint results and the evidence manifest are plain values
that `go test` can verify without root and without any external tool.

## Port order

Port in this order. Each step lands only when a parity test proves the Go
output matches the bash output over the same fixtures or inputs.

1. **Evidence manifest first** — `internal/manifest` (proposed) replacing
   `scripts/evidence-manifest.sh`. It is the largest single file, already has a
   full fixture set under `tests/fixtures/evidence/`, and its behaviour is
   already specified by `tests/evidence-manifest.bats`. Parity test: run the
   same `init` / `add-*` / `finalize` / `validate` / `verify` sequence through
   both tools and compare the resulting JSON byte-for-byte.
2. **The architecture table** — `internal/arch` (proposed) replacing `lib/arch.sh`. It is
   pure data with a small getter surface. Parity test: every getter
   (`arch_list`, `arch_triplet`, `arch_multilib_partner`, `arch_repo_dir`,
   `arch_qemu_system`, `arch_firmware`, `arch_lib_dir`, `arch_loader`,
   `arch_multilib_lib_dir`, `arch_canonical`) returns the same
   value for the official rows and for a fork-supplied `MQL_ARCH_EXTRA_ROWS`.
3. **Lint** — `internal/lint` (proposed) replacing `lib/lint.sh`. Parity test: the same
   fixture files produce the same `FHS-*`, `SPEC-*`, `DOC-PATH` and `EP-*`
   violations and the same exit codes.
4. **The build plan** — `internal/plan` (proposed) replacing `scripts/build-chain.sh`
   ordering. Parity test: the same spec list yields the same ordered plan, and
   the planner is testable without root because the plan is data.
5. **Build execution, then audit, then chroot last** — `scripts/build-chain.sh`
   execution, `lib/audit.sh` and `lib/chroot.sh` are ported last because they
   depend most on the external-command boundary (executor, overlay, `qemu`) and
   on root. Each gets a parity test against the bash version on the same inputs.

## Coexistence with bash mql

Three options for living alongside the existing `mql` during the transition.
This is a decision for the human; see Decisions for the human.

- **(a) Subcommand-by-subcommand replacement**: the Go binary implements one
  subcommand at a time and `mql` calls it for that subcommand while the rest of
  `mql` stays bash. **Cost**: low per step, keeps a single user entry point;
  **risk**: two runtimes, and the `mql` wrapper still carries the config and
  dispatch glue until the last subcommand moves.
- **(b) Separate binary name next to `mql`**: ship the Go binary under its own
  name until cutover. **Cost**: low, cleanly isolated and easy to A/B test;
  **risk**: two commands to document and remember during the transition.
- **(c) Hard switch**: replace `mql` in one move. **Cost**: simplest final
  state; **risk**: highest — a single regression removes the whole builder with
  no fallback, and every subcommand must be ported and proven before the switch.

## Verification through the gate

The repository gate today runs only `bats` and `bash -n` (see
`.github/workflows/lint.yml`). Go tests need a route into that gate.

- **Option A — bats runs `go test`/`go vet` offline**: the bats suite shells
  out to `go test ./...` and `go vet ./...` with `GOPROXY=off`. This keeps the
  gate a single harness but requires a Go toolchain on the worker station and
  the gate host.
- **Option B — the gate adds `go test` directly**: a dedicated CI step (and the
  local gate) invokes `go test` separately from bats. Cleaner separation, but
  it changes the gate definition rather than staying bats-only.

Either option needs a Go toolchain on the station and gate host; that is a
resource question for the human (see Decisions for the human).

## Decisions for the human

Each item lists its options and a recommendation, and each is **undecided**
until the human chooses.

1. **Binary name.** Options: `mql` (replace in place), `mq` (short alias), or a
   distinct name such as `maqui-build`. Recommendation: a distinct name during
   coexistence, then take over `mql` at cutover. **Undecided.**
2. **Go version floor.** Options: the newest stable at the time of the first
   commit, or a pinned older toolchain already packaged in the chroot.
   Recommendation: the newest stable available on the station and gate.
   **Undecided.**
3. **Coexistence option.** Options: (a) subcommand-by-subcommand, (b) separate
   binary, (c) hard switch. Recommendation: (a), because it keeps one entry
   point and derisks each step. **Undecided.**
4. **How Go tests reach the gate.** Options: bats runs `go test` offline, or the
   gate adds a `go test` step. Recommendation: Option A (bats calls `go test`
   offline) to keep one harness. **Undecided.**
5. **When each bash file is deleted.** Options: delete each `lib/*.sh` and
   `scripts/*.sh` immediately after its Go package passes parity, or retain the
   bash files until the whole cutover is complete. Recommendation: delete per
   package once its parity test is green, so the bash line count shrinks
   steadily. **Undecided.**
6. **Go toolchain availability on the station and gate.** Options: a Go
   toolchain is already present on both, must be installed, or must be added to
   the chroot/runners. Recommendation: confirm and pin a toolchain on both the
   worker station and the gate host now that the initial Go packages exist.
   **Undecided.**

## Out of scope

- **The runner model and privileges** — separate item `runner-model-doc`; this
  document does not change who runs what or with which privileges.
- **Delivery of the binary to hosts** — packaging the binary into an RPM and
  distributing it to the builder host and runners is a separate effort.
- **The remaining Go implementation** — this document proposes the rest of the
  port; the repository already contains `go.mod`, `cmd/maqui-build` and the
  initial `internal/specinventory`, `internal/specgraph` and `internal/pkgfs`
  packages.
