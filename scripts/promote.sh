#!/usr/bin/env bash
# scripts/promote.sh - promote testing candidates to stable
#
# Moves a release's testing candidates into the corresponding stable directory,
# but only when a passing evidence manifest proves the exact bytes that were
# tested are the bytes being promoted. Promotion is gated on
# `evidence-manifest.sh verify`: the manifest must be a passing "test" manifest
# for the same architecture, and its rpm artifacts must cover exactly the
# candidate set.
#
# Signing (T3) is assumed to have already been done on the candidate bytes, and
# remote publication of the stable directory to the public repository is a
# separate step that this script does not perform. No network, no signing, no
# rsync, no rollback.
#
# Layout: <repo-root>/<YY.MM>/<arch>/{testing,stable}
#
# Usage:
#   promote.sh --repo-root DIR --release YY.MM --arch ARCH --manifest FILE \
#       [--dry-run]
#
# Exit codes: 0 success, 1 refused/validation failure, 2 usage error.
# Diagnostics go to stderr. The one-line summary goes to stdout.

set -euo pipefail

usage() {
    cat >&2 <<'EOF'
Usage: promote.sh --repo-root DIR --release YY.MM --arch ARCH --manifest FILE [--dry-run]

  --repo-root DIR   Root of the package repository (holds YY.MM/ARCH/...)
  --release YY.MM   Release directory, e.g. 26.04 (matches ^[0-9]{2}\.[0-9]{1,2}$)
  --arch ARCH       Architecture, e.g. x86_64 (matches ^[a-z0-9_]+$)
  --manifest FILE   Evidence manifest to verify the candidate bytes against
  --dry-run         Perform every check and print what would be promoted,
                    without creating any directory or running metadata

Exit codes: 0 success, 1 refused/validation failure, 2 usage error.
EOF
}

if [[ -z "${1:-}" ]]; then
    usage
    exit 2
fi

# Resolve the evidence-manifest tool next to this script.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
EVIDENCE="$SCRIPT_DIR/evidence-manifest.sh"

# Resolve python3 up front; evidence-manifest.sh needs it too, and we use it to
# read manifest metadata (kind, arch, artifact names) without reimplementing
# JSON parsing or validation.
PYTHON3="$(command -v python3 2>/dev/null || true)"
if [[ -z "$PYTHON3" ]]; then
    echo "promote: python3 is required but was not found on PATH" >&2
    exit 2
fi

# --- Option parsing --------------------------------------------------------

repo_root=""
release=""
arch=""
manifest=""
dry_run=0

while [ $# -gt 0 ]; do
    case "$1" in
        --repo-root) repo_root="${2:-}"; shift 2 ;;
        --release)   release="${2:-}"; shift 2 ;;
        --arch)      arch="${2:-}"; shift 2 ;;
        --manifest)  manifest="${2:-}"; shift 2 ;;
        --dry-run)   dry_run=1; shift ;;
        --help|-h)
            usage
            exit 0
            ;;
        --*)
            echo "promote: unknown option: $1" >&2
            exit 2
            ;;
        *)
            echo "promote: unexpected argument: $1" >&2
            exit 2
            ;;
    esac
done

if [ -z "$repo_root" ]; then
    echo "promote: --repo-root is required" >&2
    exit 2
fi
if [ -z "$release" ]; then
    echo "promote: --release is required" >&2
    exit 2
fi
if [ -z "$arch" ]; then
    echo "promote: --arch is required" >&2
    exit 2
fi
if [ -z "$manifest" ]; then
    echo "promote: --manifest is required" >&2
    exit 2
fi

# Validate --release and --arch formats. No hard-coded architecture list.
if ! [[ "$release" =~ ^[0-9]{2}\.[0-9]{1,2}$ ]]; then
    echo "promote: --release must match ^[0-9]{2}\.[0-9]{1,2}$: $release" >&2
    exit 2
fi
if ! [[ "$arch" =~ ^[a-z0-9_]+$ ]]; then
    echo "promote: --arch must match ^[a-z0-9_]+$: $arch" >&2
    exit 2
fi

# --- Paths ----------------------------------------------------------------

testing="$repo_root/$release/$arch/testing"
stable="$repo_root/$release/$arch/stable"

# --- Manifest checks ------------------------------------------------------

# A missing or unreadable manifest is a refusal, not a usage error.
if [ ! -r "$manifest" ]; then
    echo "promote: manifest is missing or unreadable: $manifest" >&2
    exit 1
fi

# Read kind, arch and the rpm artifact names from the manifest. This only
# extracts fields; full validation is delegated to evidence-manifest.sh verify.
read_manifest() {
    "$PYTHON3" -I - "$manifest" <<'PYEOF'
import json, sys
path = sys.argv[1]
try:
    with open(path, "r", encoding="utf-8") as fh:
        m = json.load(fh)
except json.JSONDecodeError as exc:
    print("promote: manifest is not valid JSON: %s" % exc, file=sys.stderr)
    sys.exit(1)
except OSError as exc:
    print("promote: cannot read manifest %s: %s" % (path, exc), file=sys.stderr)
    sys.exit(1)
if not isinstance(m, dict):
    print("promote: manifest is not a JSON object: %s" % path, file=sys.stderr)
    sys.exit(1)
print("kind %s" % m.get("kind"))
print("arch %s" % m.get("arch"))
for a in m.get("artifacts") or []:
    name = a.get("name") if isinstance(a, dict) else None
    if isinstance(name, str) and name.endswith(".rpm"):
        print("rpm %s" % name)
PYEOF
}

manifest_info="$(read_manifest)"

manifest_kind="$(printf '%s\n' "$manifest_info" | sed -n 's/^kind //p')"
manifest_arch="$(printf '%s\n' "$manifest_info" | sed -n 's/^arch //p')"

manifest_rpm_names=()
while IFS= read -r line; do
    manifest_rpm_names+=("${line#rpm }")
done < <(printf '%s\n' "$manifest_info" | sed -n 's/^rpm //p')

if [ "$manifest_kind" != "test" ]; then
    echo "promote: manifest kind is '$manifest_kind', not 'test'" >&2
    exit 1
fi

if [ "$manifest_arch" != "$arch" ]; then
    echo "promote: manifest arch '$manifest_arch' differs from --arch '$arch'" >&2
    exit 1
fi

# --- Candidate set ---------------------------------------------------------

# The candidate set is every *.rpm directly in testing.
shopt -s nullglob
candidates=()
for f in "$testing"/*.rpm; do
    candidates+=("$f")
done
shopt -u nullglob

if [ ${#candidates[@]} -eq 0 ]; then
    echo "promote: testing has no rpm: $testing" >&2
    exit 1
fi

candidate_names=()
for f in "${candidates[@]}"; do
    candidate_names+=("$(basename "$f")")
done

# --- Byte verification -----------------------------------------------------

# Every candidate's exact bytes (sha256 + size) must match a passing manifest.
if ! "$EVIDENCE" verify "$manifest" "${candidates[@]}"; then
    echo "promote: evidence-manifest verify failed for the testing candidates" >&2
    exit 1
fi

# --- Tested set must equal candidate set exactly ---------------------------

declare -A candidate_name_set
for name in "${candidate_names[@]}"; do
    candidate_name_set["$name"]=1
done
declare -A manifest_rpm_set
for name in "${manifest_rpm_names[@]}"; do
    manifest_rpm_set["$name"]=1
done

# Extra untested rpm in testing: a candidate not listed in the manifest.
for name in "${candidate_names[@]}"; do
    if [ -z "${manifest_rpm_set[$name]:-}" ]; then
        echo "promote: testing contains an rpm not listed in the manifest: $name" >&2
        exit 1
    fi
done

# Partial promotion: a manifest rpm artifact absent from testing.
for name in "${manifest_rpm_names[@]}"; do
    if [ -z "${candidate_name_set[$name]:-}" ]; then
        echo "promote: manifest lists an rpm missing from testing: $name" >&2
        exit 1
    fi
done

# --- Stable conflict check -------------------------------------------------

# Never overwrite silently: a same-name file in stable with different bytes is
# a refusal. A same-name same-bytes file is fine (idempotent re-run).
if [ -d "$stable" ]; then
    for name in "${candidate_names[@]}"; do
        dest="$stable/$name"
        if [ -e "$dest" ] && ! cmp -s "$testing/$name" "$dest"; then
            echo "promote: stable already holds $name with different bytes" >&2
            exit 1
        fi
    done
fi

# --- Dry run ---------------------------------------------------------------

if [ "$dry_run" -eq 1 ]; then
    for name in "${candidate_names[@]}"; do
        dest="$stable/$name"
        if [ -e "$dest" ]; then
            echo "promote: would skip $name (same bytes already in stable)" >&2
        else
            echo "promote: would promote $name" >&2
        fi
    done
    echo "promote: dry run: no changes made" >&2
    exit 0
fi

# --- Promote ---------------------------------------------------------------

mkdir -p "$stable/promotions"

promoted=0
skipped=0
for name in "${candidate_names[@]}"; do
    src="$testing/$name"
    dest="$stable/$name"
    if [ -e "$dest" ]; then
        # Already present with identical bytes (checked above): idempotent skip.
        skipped=$((skipped + 1))
        continue
    fi
    # Copy (never move) into a temp file inside stable, then rename into place.
    tmp="$(mktemp "$stable/.promote.XXXXXX")"
    cp "$src" "$tmp"
    mv "$tmp" "$dest"
    promoted=$((promoted + 1))
done

# Re-verify the files now sitting in stable against the same manifest.
stable_candidates=()
for name in "${candidate_names[@]}"; do
    stable_candidates+=("$stable/$name")
done
if ! "$EVIDENCE" verify "$manifest" "${stable_candidates[@]}"; then
    echo "promote: re-verification of promoted files in stable failed" >&2
    exit 1
fi

# Store the manifest under stable/promotions keyed by its own sha256.
manifest_sha="$(sha256sum "$manifest" | awk '{print $1}')"
cp "$manifest" "$stable/promotions/$manifest_sha.json"

# Regenerate repository metadata for the stable directory.
createrepo_cmd="${MQL_CREATEREPO:-createrepo_c}"
if ! "$createrepo_cmd" --update "$stable"; then
    echo "promote: metadata update failed ($createrepo_cmd --update $stable)" >&2
    exit 1
fi

echo "promote: promoted $promoted, skipped $skipped"
