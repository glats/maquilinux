# Promotion

Promotion moves a release's `testing` candidates into `stable`, but only when a
passing evidence manifest proves that the exact bytes being shipped are the
exact bytes that were tested. The tool is `scripts/promote.sh`; it builds on
`scripts/evidence-manifest.sh` and never reimplements hashing or validation.

## Purpose

A candidate rpm in `testing` becomes eligible for `stable` only after a test
stage has recorded a passing manifest that covers exactly those bytes.
Promotion is the single, audited gate between "tested" and "stable", so a
controlled rollout cannot silently ship untested, tampered, or partial content.

## Layout

Promotion works against the agreed repository layout:

```
<repo-root>/<YY.MM>/<arch>/testing   candidates awaiting promotion
<repo-root>/<YY.MM>/<arch>/stable    promoted, stable packages
<repo-root>/<YY.MM>/<arch>/stable/promotions/   stored manifests (one per run)
```

`YY.MM` is the release directory (for example `26.04`), and `arch` is the
architecture (for example `x86_64`). The candidate set is every `*.rpm` that
sits directly in `testing`. Promotion copies those files into `stable` (it
never moves them) and stores a copy of the manifest under `stable/promotions/`
keyed by the manifest's own SHA-256.

## CLI

```
scripts/promote.sh --repo-root DIR --release YY.MM --arch ARCH \
    --manifest FILE [--dry-run]
```

| Flag | Meaning |
|------|---------|
| `--repo-root DIR` | Root of the package repository (holds `YY.MM/ARCH/...`) |
| `--release YY.MM` | Release directory; must match `^[0-9]{2}\.[0-9]{1,2}$` |
| `--arch ARCH` | Architecture; must match `^[a-z0-9_]+$` (no hard-coded list) |
| `--manifest FILE` | Evidence manifest to verify the candidate bytes against |
| `--dry-run` | Run every check and print what would be promoted; create nothing |

Exit codes match `evidence-manifest.sh`: `0` success, `1` refused/validation
failure, `2` usage error. Diagnostics go to stderr; the one-line summary goes to
stdout.

## How it verifies

Promotion calls `evidence-manifest.sh verify MANIFEST <candidate rpms>`, which
validates the manifest, requires its `result` to be `pass`, and requires every
candidate's SHA-256 and size to match an artifact entry. It additionally checks
that:

- the manifest `kind` is `test`;
- the manifest `arch` equals `--arch`;
- the tested set equals the candidate set exactly (every manifest `.rpm`
  artifact is present in `testing`, and every `testing` rpm is listed in the
  manifest);
- `stable` does not already hold a same-name file with different bytes.

On success it copies each rpm into `stable` (via a temp file then `mv`),
re-verifies the copied files in `stable`, stores the manifest, and regenerates
metadata with `createrepo_c --update <stable>`.

## Refusal rules

Promotion refuses (exit 1, `stable` left byte-for-byte unchanged) when:

- `--manifest` is missing or unreadable;
- the manifest kind is not `test`, or its arch differs from `--arch`;
- `testing` has no rpm;
- `evidence-manifest.sh verify` fails (invalid manifest, result not `pass`, or
  any rpm not matching a manifest artifact by SHA-256 and size);
- an rpm artifact listed in the manifest is absent from `testing` (partial
  promotion), or a `testing` rpm is not listed in the manifest (extra,
  untested content);
- `stable` already holds a file of the same name with different bytes.

Each refusal names the reason and the offending file.

## What it does not do

- **Signing**: signing (T3) is assumed done on the candidate bytes before
  promotion. This script does not sign.
- **Remote publication**: publishing `stable` to the public repository is a
  separate step. This script does no network, rsync, or mirror work.
- **Rollback**: promotion is additive and idempotent; it provides no rollback.

## ODD links

- `cli-mvp/T6` and `cli-mvp/D4` (controlled rollout, tested-byte promotion).
- `distro-quality-stack/T12` (the testing-to-stable release gate).
