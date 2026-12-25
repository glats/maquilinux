# Maqui Linux distribution architecture

Status: accepted direction, with open decisions marked below.  
Last updated: 2026-12-25

Maqui Linux keeps its RPM identity while moving package layout, build planning and delivery toward a deterministic, parallel and community-extensible model. This document records the direction so future work does not reopen accepted decisions by accident.

## Quick path

1. Read **Accepted decisions** before changing package layout, package format or the build model.
2. Check **Open decisions** before choosing a parser, scheduler backend or configuration DSL.
3. Follow **Implementation order** and **Repository rules** when preparing a change.
4. Update this document when a decision changes. Do not leave a new direction only in a chat, issue or local branch.

## Accepted decisions

| Area | Decision |
|------|----------|
| Distribution identity | RPM spec is the single source of truth for package definitions. RPM, DNF5, OpenRC, glibc and GCC remain the official identity. The Debian-like filesystem and multiarch layout is a compatibility/layout decision, not a move to Debian packaging. Changing package format, official init system or official architecture requires an explicit update to `docs/DISTRO-IDENTITY.md` and this document. |
| Package and source layout | Start with the hybrid model: one core monorepo with one directory per source package, plus external or community repositories using the same package-manifest contract. The contract must not depend on whether a package lives in the core monorepo or another Git repository, so per-package repositories can be adopted later without changing the scheduler. Migration from flat `SPECS/` and `SOURCES/` must preserve the built RPM contents. |
| Build engine and configuration | Use a Go build engine, following `docs/go-builder.md`. Keep a typed internal build plan; do not write a custom DSL now. A future frontend may use Starlark, CUE or another language if real package recipes need it. The exact initial configuration format remains open. |
| Queue and workers | The preferred starting point is a Go scheduler with a persistent queue and pull-based workers: leases, heartbeats, retries and semaphores. Use SQLite for local or single-host development and Postgres for multiple controllers or workers. Worker execution stays pluggable: local overlay chroot first, containers or VMs later, Kubernetes as an optional backend. The Git-branch queue in `DESIGN_BUILD_QUEUE.md` is a prototype/reference, not the final scheduler. Evaluate OBS, COPR and Koji before locking the release backend. |
| Dependency matrix | Use a dynamic ready queue of build nodes keyed by `(source, version, release, arch, profile, variant)`. A node becomes ready only when all providers required by its RPM metadata (`BuildRequires`, `Provides`, virtual provides, architecture and multilib rules) are complete for that build. Every build plan points to an immutable repository snapshot. Semaphores apply per package, version, architecture and resource. Dependency cycles are not invented by the scheduler; they require an explicit bootstrap package or recipe. Content-addressed result caching is a later layer. |
| Official and community repositories | Keep the official core separate from community repositories. Every repository has its own namespace, signing key, base snapshot and trust policy. The package-manifest contract must allow a community package to come from a Git repository or a source RPM. A Fedora COPR-like self-service model is the intended future direction, with COPR, OBS and Koji as references. |
| Desktop order | Consolidate MATE as the baseline and regression path first (`7B`). Add Cinnamon as the next new desktop (`7A`). Generalise multi-desktop profiles and community desktop content afterwards (`7C`). Define the profile model before adding more desktops, and keep OpenRC compatibility checks in the qualification path. |

At the time of this decision the repository had 359 flat spec files, flat `SPECS/` and `SOURCES/` directories, and roughly 6.3k lines of Bash in `mql` and `lib/`. `Distro.md` is historical input; `odd/roadmap.md` treats its old desktop and packaging proposals as context rather than current requirements.

## Open decisions

| Decision | Options | Current preference |
|----------|---------|--------------------|
| Initial configuration format | Strict JSON using only the Go standard library; TOML or YAML with an audited parser; extend the current `maqui-build.yaml` | Validate the typed Go schema with a small prototype. JSON is the zero-dependency fallback; choose TOML/YAML only if packager ergonomics justify the parser dependency. |
| Scheduler persistence and release backend | Own Go service with SQLite/Postgres; evaluate OBS, COPR or Koji as the release system; Kubernetes-native scheduling | Start with the portable Go service and a local worker. Reassess COPR-like hosting after the first parallel build matrix works. |
| Future configuration DSL | No DSL; Starlark as an optional frontend; CUE for schema/validation; Pkl or another language | No DSL until recipes prove the need. If logic becomes necessary, Starlark is the preferred first candidate because it is deterministic, Go-embeddable and used by build systems. |
| Repository migration target | `packages/<source>/` in the core monorepo plus a repository manifest for external sources; per-package Git repositories later | Keep the package directory name and manifest contract explicit before migrating files; do not let the first migration shape the external-repo API. |

## Options considered

| Area | Options | Why they are not the default now |
|------|---------|------------------------------------|
| Build scheduling | Git-branch queue; own Go service with SQLite/Postgres; Kubernetes Argo/Tekton/Kueue; OBS, COPR, Koji; Debian buildd/wanna-build | Git conflicts under concurrency; Kubernetes tools do not own package dependency graphs; OBS/COPR/Koji are proven but heavier or more opinionated; buildd is useful as an architectural reference. |
| Remote execution and caching | BuildGrid, Buildbarn, Buildfarm and REAPI compatible servers | They execute actions and cache content well, but do not model RPM releases, channels, signing or distro profiles. They can become an optional execution backend later. |
| Configuration languages | Typed JSON/TOML/YAML; Starlark; CUE; Pkl; Jsonnet; HCL; Nix | A language without a current need adds a second source of truth and learning cost. Nix would mix host configuration with distribution recipes. |
| Repository systems | Core monorepo; per-package repositories; community repositories like COPR; OBS/Koji | The hybrid core-plus-community contract covers growth without starting with hundreds of repositories. |

## Implementation order

1. Confirm the open decisions and update this document.
2. Inventory the current specs: RPM metadata, dependencies, architectures, profiles and build resources. Do not change package contents in this step.
3. Migrate the core package layout and add the package-manifest contract while keeping compatibility with existing `mql` paths and tests.
4. Implement the Go planner, local scheduler and pull workers. Add parity checks against the current dependency order and evidence manifests.
5. Add community repository manifests, separate namespaces and signing policy. Reassess a COPR-like self-service layer, Kubernetes workers or REAPI caching only after the local matrix works.
6. Run MATE as the desktop regression path, then add Cinnamon as the next new desktop, then multi-desktop profiles.

## Repository rules

- Keep the RPM spec as the package's source of truth. Package directories, generated indexes and manifests must not become a second definition of the same package.
- Use one directory per source package after migration, with pinned sources or checksums, explicit patches, metadata and tests. Do not commit build artifacts.
- Prefer the existing `mql lint` checks and Bats tests over a new linter. Extend a gate when a rule can be checked automatically; keep prose-only rules in this document or an ADR.
- Follow the minimal-code rule from the project's Ponytail guidance: no speculative abstraction, no wrapper without a caller, and a `shortcut:` comment when a known limit is intentional. Non-trivial branches, parsers and state transitions need a small automated check.
- Git hooks may run fast local checks, but CI and repository gates remain the enforcement point. Agents and contributors must read this document before changing layout, build scheduling or repository policy.
- Keep machine names out of versioned files. Use stable project-owned endpoints and role-based configuration; `mql lint endpoints` enforces the current endpoint rule.

## Review checklist

- [ ] Does the change preserve the RPM spec as the package source of truth?
- [ ] Does it follow the hybrid package-manifest contract and one-directory-per-package layout?
- [ ] Does the scheduler still derive build nodes from RPM metadata and immutable snapshots?
- [ ] Are official and community signing, namespace and snapshot boundaries unchanged?
- [ ] Is the rule checked by an existing `mql lint` gate or test, or recorded in an ADR?

## Related documents

- `docs/DISTRO-IDENTITY.md` for the canonical distribution identity.
- `DESIGN_BUILD_QUEUE.md` for the earlier queue proposal and its worker data model.
- `docs/go-builder.md` for the Go builder shape and migration boundaries.
- `agent_docs/external-contributors.md` for the per-PR overlay isolation design.
- `docs/PORTING.md` and `docs/support-matrix.md` for fork and architecture boundaries.
- `Distro.md` for historical intent and `odd/roadmap.md` for current delivery boundaries.

## Next step

Confirm the open decisions with a small Go schema and scheduler prototype, then start with the package inventory in step 2 of **Implementation order**. Update this document when a choice is made.
