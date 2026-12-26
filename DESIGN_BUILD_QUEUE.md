# Maqui Linux Distributed Build Queue — Design Document

**Status**: Proposal (not implemented)  
**Target**: First delivery boundary — Rust + rpm-sequoia unblock  
**Based on**: `scripts/build-chain.sh`, `lib/build.sh`, `lib/chroot.sh`, `agent_docs/build-workflow.md`, `maqui-distro-build` skill, `docs/go-builder.md`, `docs/runner-model.md`, `docs/build-queue.md` (pull-queue-doc)

---

## 1. Queue Data Model

### Storage Format
Queue state lives as **JSON files on a git branch** (Option (a) from `docs/build-queue.md`) — chosen for atomic claims via push rejection, built-in audit trail, and no extra service. Large artifacts (RPMs, logs) stored separately in artifact store, referenced by hash.

```
queue/
├── requests/           # BuildRequest JSON files (one per request)
│   └── <ULID>.json
├── claims/             # BuildClaim JSON files
│   └── <ULID>.json
├── results/            # BuildResult JSON files
│   └── <ULID>.json
├── workers/            # WorkerRegistration JSON files
│   └── <worker-id>.json
├── deps/               # DependencyEdge JSON files
│   └── <ULID>.json
└── index.json          # Lightweight index: {request_id → status, updated_at}
```

### Core Entities

| Entity | Key Fields | Purpose |
|--------|------------|---------|
| **BuildRequest** | `id` (ULID), `spec_name`, `git_revision`, `architectures[]`, `priority`, `status`, `depends_on[]` | Immutable build instruction; never edited after submit |
| **BuildClaim** | `request_id`, `worker_id`, `worker_class`, `lease_expires_at`, `heartbeat_at` | Lease on a request; atomic claim via git push |
| **BuildResult** | `request_id`, `status`, `rpms[]`, `log_path`, `manifest_path`, `exit_code` | Immutable outcome; written once atomically |
| **WorkerRegistration** | `worker_id`, `worker_class` (heavy/light), `capabilities[]`, `max_parallel` | Worker self-registration; heartbeat = liveness |
| **DependencyEdge** | `request_id`, `provider_spec`, `provider_request_id`, `resolved` | Explicit dep graph for topological ordering |

### Status Enum (BuildRequest)
```
PENDING → PLANNED → CLAIMED → BUILDING → BUILT → SIGNED → PUBLISHED
                ↓           ↓          ↓
              FAILED     ABANDONED   FAILED
                ↓           ↓
              PENDING    PLANNED    (retry / reclaim)
                ↓
              SKIPPED    (--skip-built honored)
```

---

## 2. Worker Protocol

### Pull Loop (per worker)
```
while true:
  1. POLL queue for PENDING/PLANNED requests matching worker_class & capabilities
  2. FILTER: only requests where all depends_on[] are BUILT/SIGNED/PUBLISHED
  3. SORT: topological order (dependency depth first), then priority, then submitted_at
  4. CLAIM: attempt atomic claim (git commit adding claim file)
     - On conflict (push rejected): backoff + retry
  5. HEARTBEAT: update claim.heartbeat_at every 30s during build
  6. BUILD: execute in overlay chroot (see Build Execution below)
  7. STAGE: write RPMs + log + evidence manifest to private work area
  8. COMMIT RESULT: atomic move to results/ + update request status
  9. RELEASE: delete claim file (lease released)
```

### Claim Atomicity
- **Git branch**: `git commit` adding `claims/<request-id>.json` — push rejection = another worker won
- **Lease**: 4h for heavy, 1h for light; expires → claim moves to ABANDONED, request back to PLANNED
- **Heartbeat**: Required every 60s; missing → lease treated as expired

### Worker Capabilities (matching BuildRequest requirements)
| Capability | Heavy Worker | Light Worker |
|------------|--------------|--------------|
| `kvm` | ✓ | ✓ |
| `sudo-overlay` (CAP_SYS_ADMIN) | ✓ | ✓ |
| `rust-toolchain` | ✓ | ✗ |
| `rpm-sequoia` | ✓ | ✗ |
| `heavy-memory` (>8GB) | ✓ | ✗ |
| `multiarch` | ✓ | ✓ (opt) |

### Build Execution (inside worker)
```bash
# 1. Mount overlay chroot (requires sudo/CAP_SYS_ADMIN)
mql chroot mount

# 2. Install BuildRequires from local repo
mql chroot --exec "dnf install -y $(parse_buildrequires packages/<spec>/<spec>.spec)"

# 3. Build RPM
mql build <spec> --arch=x86_64 [--both]  # captures stdout/stderr to log file

# 4. Generate evidence manifest
scripts/evidence-manifest.sh init ...
scripts/evidence-manifest.sh add-input ... packages/<spec>/<spec>.spec
scripts/evidence-manifest.sh add-artifact ... RPMS/<arch>/<pkg>.rpm
scripts/evidence-manifest.sh add-check ... build 0 --command "rpmbuild ..."
scripts/evidence-manifest.sh finalize ...

# 5. Unmount
mql chroot umount
```

---

## 3. Dependency Resolution Algorithm

### Input: BuildRequest for spec `X`
### Output: `depends_on[]` populated with provider request IDs; request marked `PLANNED`

```
resolve_deps(request_id, spec_name):
  parse packages/<spec>/<spec>.spec → BuildRequires[]
  
  for each dep in BuildRequires:
    # 1. Check if already installed in chroot (cached)
    if rpm -q <dep> in chroot: continue
    
    # 2. Check local RPM repo
    if exists RPMS/<arch>/<dep>-*.rpm:
      record DependencyEdge(resolved=true, provider_request_id=null)
      continue
    
    # 3. Check for spec
    if exists packages/<dep>/<dep>.spec:
      # 3a. Enqueue or find existing request for dep
      dep_request = find_or_enqueue(dep)
      # 3b. RECURSE: resolve dep's deps first
      resolve_deps(dep_request.id, dep)
      # 3c. After dep builds, it will be installed by worker
      record DependencyEdge(resolved=false, provider_request_id=dep_request.id)
      add dep_request.id to depends_on[]
      continue
    
    # 4. MISSING PROVIDER — hard stop
    record DependencyEdge(resolved=false, provider_request_id=null)
    mark request FAILED (missing provider)
    return ERROR

  # All deps have providers (RPM or queued request)
  if any DependencyEdge unresolved:
    mark request PLANNED (waiting for providers to build)
  else:
    mark request PLANNED (ready for immediate claim)
```

### Cycle Detection
- Build dependency graph during resolution
- If cycle detected (A→B→C→A): **BOOTSTRAP CONTRACT**
  - Human creates minimal bootstrap spec (e.g., `rust-bootstrap` without `rust` dep)
  - Build bootstrap → install → rebuild full version
  - Queue system does NOT auto-invent bootstraps

### Multiarch
- x86_64 built first; i686 depends on x86_64 -devel packages
- Separate BuildRequest per arch, linked by `depends_on`

---

## 4. State Transitions

### Valid Transitions (enforced by queue writer)

| From → To | Trigger | Guard |
|-----------|---------|-------|
| PENDING → PLANNED | Dep resolver completes | All BuildRequires have providers |
| PENDING → FAILED | Dep resolver finds missing provider | No spec + no RPM for BuildRequire |
| PENDING → SKIPPED | --skip-built / --continue | RPMs exist in artifact store |
| PLANNED → CLAIMED | Worker atomic claim | Claim commit succeeds |
| PLANNED → PENDING | Provider build failed | Dep request status = FAILED |
| CLAIMED → BUILDING | Worker starts build | Chroot mounted, deps installing |
| CLAIMED → ABANDONED | Lease expires (no heartbeat) | `now > lease_expires_at` |
| BUILDING → BUILT | rpmbuild exit 0 | RPMs produced, manifest finalized |
| BUILDING → FAILED | rpmbuild exit ≠ 0 | Error logged, manifest finalized |
| BUILT → SIGNED | Signer pulls & signs | Signer verifies hashes, signs RPMs |
| SIGNED → PUBLISHED | Publisher promotes | `promote.sh` succeeds |
| FAILED → PENDING | Human retry | `retry_count < max_retries` |
| ABANDONED → PLANNED | New worker claims | Claim accepted on expired request |

### Invariants
- **Never** PENDING → BUILT (must pass through CLAIMED/BUILDING)
- **Never** CLAIMED → BUILT (must pass through BUILDING)
- **Never** BUILT → FAILED (terminal success)
- **ABANDONED** only from CLAIMED (lease expiry)

---

## 5. Failure Handling

### Failure Classification (at build exit)

| Class | Cause | Retryable? | Action |
|-------|-------|------------|--------|
| `DEP_MISSING` | BuildRequires not resolvable | No | Mark FAILED, alert human |
| `BUILD_ERROR` | rpmbuild compilation/link error | Yes (max 2) | Auto-heal if `--heal`, else retry |
| `CHROOT_ERROR` | Mount/umount/overlay failure | Yes (once) | `mql chroot --reset`, retry |
| `TIMEOUT` | Build exceeds lease | Conditional | Extend lease if worker alive; else reclaim |
| `WORKER_CRASH` | Lease expired, no heartbeat | Yes | Reclaim by new worker |
| `NETWORK` | Source fetch / repo sync fail | Yes (max 1) | Retry with backoff |

### Auto-Heal (opt-in via `--heal` flag on request)
- Fixes: missing `%files`, `%doc` dirs, C23/GCC15 `nullptr`, trivial spec syntax
- Runs **once** per failure; if heal succeeds → retry; if fails → non-retryable

### Chroot Reset Protocol
```
mql chroot umount --force
mql chroot reset      # clears upper/work layers
mql chroot mount      # fresh overlay
```
Discards all build-time state; guarantees clean retry.

### Abandoned Claim Recovery
- Background reaper (or polling worker) scans `claims/` for `lease_expires_at < now`
- Moves claim → `ABANDONED`, request → `PLANNED`
- Partial work area discarded (never published — atomic commit ensures this)

### Max Retries & Parking
- Default: `max_retries = 2`
- On `retry_count >= max_retries`: mark `FAILED` + `parked=true`
- Parked requests require human: inspect log, fix spec, re-submit

---

## 6. First Delivery Boundary: Rust + rpm-sequoia Unblock

### Goal
Enable building `rust` (multi-hour, heavy) and `rpm-sequoia` (depends on rust) on ThinkCentre, with light workers handling parallel leaf packages. Results visible centrally.

### Phased Plan

| Phase | Duration | Deliverable | Evidence |
|-------|----------|-------------|----------|
| **0: Foundation** | Week 0 | Queue store (git branch), data model, worker registration, dep resolver | `queue/` structure + `index.json`; resolver tests pass |
| **1: Worker Pull Loop** | Week 1-2 | Poll → claim → build → commit result; chroot integration; evidence manifests | Heavy worker builds `hello-world.spec` end-to-end; manifest verifies |
| **2: Heavy Worker (ThinkCentre)** | Week 2-3 | Deploy with rust-toolchain, rpm-sequoia, sudo overlay; build rust bootstrap chain | `rust` → `rust-std` → `cargo` → `rustc` all SUCCESS; `rpm-sequoia` builds |
| **3: Light Workers + Results API** | Week 3-4 | rog + 1 more light worker; Results API (query status, stream logs, download) | Parallel builds of 10+ leaf specs; API returns live status |
| **4: Hardening & CI** | Week 4-5 | Lease monitoring, auto-reclaim, retry policy, GitHub webhook trigger, dep graph viz | Abandoned claim reclaimed in <5min; webhook enqueues on push |
| **5: Go Builder Integration** | Week 5-6 | Replace bash `build-chain.sh` with `internal/plan`; parity tests green | Go binary produces identical build order + manifests |

### Unblock Criteria (Phase 2 Complete)
- [ ] `rust` builds successfully on ThinkCentre (x86_64, ~3-4h)
- [ ] `rpm-sequoia` builds using that rust (verifies RPM read/write/sign)
- [ ] Evidence manifests for both pass `scripts/evidence-manifest.sh verify`
- [ ] Results API shows both builds with logs + artifacts downloadable

### Out of Scope for First Boundary
- Signer/publisher integration (separate roles, separate hosts)
- Fork build gating (lint-only for forks per runner-model decision)
- Go builder cutover (Phase 5)
- Multiarch i686 (x86_64 only first)

---

## 7. Key Design Decisions (from referenced docs)

| Decision | Source | Rationale |
|----------|--------|-----------|
| Queue = git branch | `docs/build-queue.md` Option (a) | Atomic claims, audit trail, no DB |
| Workers pull, not push | `docs/build-queue.md` | No hub scheduler; survives power-off |
| Roles not machines | `docs/runner-model.md` | Signer/publisher never on build runner |
| Evidence manifests | `docs/evidence-manifest.md` | Promotion verifies exact tested bytes |
| Overlay chroot | `agent_docs/chroot-lifecycle.md` | Isolated builds, reset on failure |
| Go builder | `docs/go-builder.md` | Single static binary, testable plans |
| Heavy/light split | `docs/runner-model.md` | ThinkCentre for rust/kernel; others for leaf |

---

## 8. Risks & Mitigations

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| Git history bloat from claims/results | Medium | Medium | Prune policy: keep 30 days; archive old |
| Clock skew breaks leases | Low | High | NTP on all hosts; lease > 2x max build time |
| Chroot mount requires sudo | High | High | Narrow sudoers entry; document exact commands |
| Rust build OOM on ThinkCentre | Medium | High | Swap file; monitor memory; single rust at a time |
| Dependency cycle not detected | Low | High | Graph cycle check in resolver; bootstrap contract |

---

## 9. Next Steps (for implementation)

1. **Prototype queue store**: `queue/` layout + `index.json` + atomic claim via `git commit --allow-empty -m "claim <id>"`
2. **Worker skeleton**: poll loop + claim + heartbeat + chroot mount + `mql build` exec
3. **Dep resolver**: parse `BuildRequires` → match providers → emit `depends_on[]`
4. **Evidence manifest**: reuse `scripts/evidence-manifest.sh` as-is (Python stdlib only)
5. **Results API**: read-only HTTP serving `queue/` + artifact store index
6. **Deploy ThinkCentre worker**: install rust-toolchain, rpm-sequoia, configure sudoers

---

*This design extends the existing Maqui build workflow without replacing `mql`, `lib/*.sh`, or `scripts/*.sh` — they remain the execution layer. The queue adds coordination, persistence, and visibility.*