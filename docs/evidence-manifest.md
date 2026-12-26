# Evidence manifest

Maqui Linux records every stage exit as a JSON **evidence manifest**. A test,
build and ship stage each ends with a manifest describing exactly what was run,
what bytes went in, what bytes came out, and whether the checks passed.
Promotion (a later step) refuses bytes that do not match a passing manifest;
see [Promotion](promotion.md).

This document defines the format (schema version 1) and the CLI that writes and
checks it. The tool only defines and tests the format; it does not run builds,
VMs or publications, and it is not wired into any workflow.

## Purpose

A manifest is the durable, machine-checkable proof of a stage exit. It records:

- the stage, delivery boundary and ODD task the evidence counts toward;
- the runner role (never a machine name);
- the exact input and output bytes by SHA-256 (and size, for artifacts);
- each check that was run and its exit status;
- an overall `pass`/`fail` result.

Promotion verifies that the bytes being shipped are the exact bytes a passing
manifest recorded as tested. A manifest that fails validation, or whose result
is not `pass`, is refused.

## Tooling

The CLI is a single Bash script, `scripts/evidence-manifest.sh`.
All JSON and hashing work is delegated to `python3 -I` (isolated mode) using
only the standard library (`json`, `hashlib`, `re`, `os`, `sys`, `datetime`,
`tempfile`). There is no `jq`, no pip packages and no network access. The script
fails with a clear message if `python3` is missing. Data is passed to the
embedded Python through argv and files, never interpolated into code.

## Format v1

The top-level object has this shape (the validator enforces it):

```json
{
  "schema": "maquilinux-evidence/1",
  "kind": "test",
  "stage": "R1",
  "odd_task": "cli-mvp/T4",
  "role": "builder",
  "arch": "x86_64",
  "git_revision": "0123456789abcdef0123456789abcdef01234567",
  "started_at": "2026-11-11T19:00:00Z",
  "finished_at": "2026-11-11T19:05:00Z",
  "inputs": [
    { "name": "packages/bash/bash.spec", "sha256": "<64 lowercase hex>" }
  ],
  "artifacts": [
    { "name": "bash-5.2-1.m264.x86_64.rpm", "sha256": "<64 lowercase hex>", "size": 1234 }
  ],
  "checks": [
    { "id": "boot", "command": "qemu-system-x86_64 ...", "exit": 0 }
  ],
  "result": "pass"
}
```

### Fields

| Field | Required | Constraint |
|-------|----------|------------|
| `schema` | yes | must be `maquilinux-evidence/1` |
| `kind` | yes | one of `test`, `build`, `ship` |
| `stage` | yes | one of `R1`, `R2`, `R3`, `R4`, `none` (the delivery boundary the evidence counts toward) |
| `odd_task` | no | a string, the ODD task ID (beads link ODD IDs) |
| `role` | yes | one of `builder`, `signer`, `publisher`, `qualifier`; the runner role, never a host name |
| `arch` | yes | matches `^[a-z0-9_]+$`; official values are `x86_64` and `i686`, but the list is not hard-coded |
| `git_revision` | yes | 40 lowercase hex characters |
| `started_at` | yes | UTC RFC 3339 timestamp, e.g. `2026-11-11T19:00:00Z` |
| `finished_at` | yes | UTC RFC 3339 timestamp, not before `started_at` |
| `inputs` | yes | list of `{ "name", "sha256" }`; input hashes (specs, sources, the ISO under test); names unique per list; `sha256` is 64 lowercase hex |
| `artifacts` | yes | list of `{ "name", "sha256", "size" }`; the exact tested or produced bytes; names unique per list; `size` is a non-negative integer |
| `checks` | yes | list of `{ "id", "command", "exit" }`; at least one; `id` is unique and matches `^[a-z0-9][a-z0-9._-]*$`; `exit` is an integer 0-255 |
| `result` | yes | `pass` or `fail`; `pass` if and only if every check `exit` is 0 |

### Validation rules

- Unknown top-level keys are rejected, so a typo cannot hide.
- `names` inside `inputs` and `artifacts` are unique per list.
- No field value may contain an mDNS host token (a name ending in `` `.local` ``),
  because the repository is public. The endpoint lint rule `EP-HOST` describes
  the same constraint.

## CLI

`scripts/evidence-manifest.sh <command> ...` exits 0 on success, 1 on a
validation failure, and 2 on a usage error. Diagnostics go to stderr.

| Command | Effect |
|---------|--------|
| `init FILE --kind K --stage S --role R --arch A [--odd-task T] [--git-revision REV]` | write a new manifest with `started_at = now` (UTC), empty lists and `result: "fail"`. `--git-revision` defaults to `git rev-parse HEAD` of the current directory and fails if that cannot be resolved. |
| `add-input FILE PATH [--name NAME]` | hash `PATH` (SHA-256) and append an input entry; the name defaults to `PATH`. Refuses duplicates. |
| `add-artifact FILE PATH [--name NAME]` | hash `PATH` (SHA-256) and record its size; the name defaults to the basename. Refuses duplicates. |
| `add-check FILE ID EXIT [--command STRING]` | append a check result; `EXIT` is an integer 0-255. |
| `finalize FILE` | set `finished_at = now` and `result` from the checks, then validate. Refuses to finalize with zero checks. |
| `validate FILE` | full schema validation; prints one line per problem. |
| `verify FILE PATH...` | validate, require `result: "pass"`, then require every `PATH`'s SHA-256 and size to match an artifact entry; exits 1 naming each mismatching or unlisted `PATH`. This is the hook promotion calls. |

Writes are atomic (a temp file in the same directory, then `mv`), so an
interrupted run never leaves a half-written manifest. Set `MQL_EVIDENCE_NOW`
to an RFC 3339 UTC timestamp to override "now" for deterministic tests.

## Example

```bash
scripts/evidence-manifest.sh init ev.json --kind test --stage R1 \
    --role builder --arch x86_64 --odd-task cli-mvp/T4
scripts/evidence-manifest.sh add-input ev.json packages/bash/bash.spec
scripts/evidence-manifest.sh add-artifact ev.json bash-5.2-1.m264.x86_64.rpm
scripts/evidence-manifest.sh add-check ev.json boot 0 --command "true"
scripts/evidence-manifest.sh finalize ev.json
scripts/evidence-manifest.sh verify ev.json bash-5.2-1.m264.x86_64.rpm
```

## Roles, not machines

Manifests name a **role** (`builder`, `signer`, `publisher`, `qualifier`), never
a host. A machine identity is not portable evidence and can leak a private
endpoint into a public repository. Keep machine names out of every field.

## Tests

Behavioral coverage lives in `tests/evidence-manifest.bats` with fixtures under
`tests/fixtures/evidence/`.
