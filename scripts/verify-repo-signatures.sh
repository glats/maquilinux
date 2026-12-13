#!/usr/bin/env bash
# scripts/verify-repo-signatures.sh - Report which key signed each RPM of a repository tree
#
# Read-only: it queries rpm and rpmkeys and never signs, imports or writes.
#
# Usage: verify-repo-signatures.sh [--expect FINGERPRINT] DIR...
#
#   --expect FINGERPRINT  full 40-hex fingerprint of the signing (sub)key the
#                         whole tree must be signed by; an RPM signed by any
#                         other key is flagged UNEXPECTED and fails the run
#
# stdout: one line per RPM, "<KEYID|UNSIGNED|CORRUPT><TAB><path>[<TAB>UNEXPECTED]",
# then a summary by key; summary lines start with "# ".
# Exit codes: 0 every RPM is signed (and by the expected key), 1 an RPM is
# unsigned, corrupt or signed by another key, or the tree holds no RPM,
# 2 usage error.

set -euo pipefail

usage() {
    cat >&2 <<'EOF'
Usage: verify-repo-signatures.sh [--expect FINGERPRINT] DIR...

  --expect FINGERPRINT  full 40-hex fingerprint of the signing key every RPM
                        must be signed by (a short key ID is refused)

Exit codes: 0 all signed, 1 unsigned/corrupt/unexpected signer, 2 usage error.
EOF
}

if ! command -v rpm >/dev/null 2>&1 && [[ -z "${MQL_VERIFY_IN_NIX:-}" ]] && command -v nix >/dev/null 2>&1; then
    MQL_VERIFY_IN_NIX=1 exec nix shell nixpkgs#rpm -c "$0" "$@"
fi

expect_id=""
dirs=()
while (($#)); do
    case "$1" in
        --expect)
            [[ $# -ge 2 ]] || { usage; exit 2; }
            if [[ ! "$2" =~ ^[0-9A-Fa-f]{40}$ ]]; then
                echo "verify-repo-signatures: --expect needs a full 40-hex fingerprint, not '$2'" >&2
                exit 2
            fi
            expect_id="${2: -16}"
            expect_id="${expect_id^^}"
            shift 2
            ;;
        -h|--help) usage; exit 0 ;;
        -*) echo "verify-repo-signatures: unknown option $1" >&2; usage; exit 2 ;;
        *) dirs+=("$1"); shift ;;
    esac
done

[[ ${#dirs[@]} -gt 0 ]] || { usage; exit 2; }
for dir in "${dirs[@]}"; do
    [[ -d "$dir" ]] || { echo "verify-repo-signatures: not a directory: $dir" >&2; exit 2; }
done

signer_of() {
    local rpm_file="$1" sigs id check
    sigs="$(rpm -qp --nosignature --qf '%{RSAHEADER:pgpsig}\n%{DSAHEADER:pgpsig}\n' "$rpm_file" 2>/dev/null)" || {
        echo CORRUPT
        return
    }
    check="$(rpmkeys -Kv "$rpm_file" 2>&1 || true)"
    if grep -qE '^([[:space:]]+|error:).*BAD' <<<"$check"; then
        echo CORRUPT
        return
    fi
    id="$(sed -n 's/.*[Kk]ey ID \([0-9A-Fa-f]\{16\}\).*/\1/p' <<<"$sigs" | head -n 1)"
    if [[ -n "$id" ]]; then
        echo "${id^^}"
    elif ! grep -qv '^(none)$' <<<"$sigs"; then
        echo UNSIGNED
    else
        echo "verify-repo-signatures: unrecognised signature format for $rpm_file" >&2
        echo CORRUPT
    fi
}

declare -A count=()
total=0
unexpected=0
while IFS= read -r -d '' rpm_file; do
    total=$((total + 1))
    signer="$(signer_of "$rpm_file")"
    count[$signer]=$(( ${count[$signer]:-0} + 1 ))
    if [[ -n "$expect_id" && "$signer" != "$expect_id" && "$signer" != UNSIGNED && "$signer" != CORRUPT ]]; then
        unexpected=$((unexpected + 1))
        printf '%s\t%s\tUNEXPECTED\n' "$signer" "$rpm_file"
    else
        printf '%s\t%s\n' "$signer" "$rpm_file"
    fi
done < <(find "${dirs[@]}" -type f -name '*.rpm' -print0 | sort -z)

if ((total == 0)); then
    echo "verify-repo-signatures: no RPM found under ${dirs[*]}" >&2
    exit 1
fi

echo "# summary: $total RPMs"
for key in "${!count[@]}"; do
    printf '#   %s  %s\n' "$key" "${count[$key]}"
done | sort -k3,3nr -k2,2
[[ -z "$expect_id" ]] || echo "#   unexpected signer: $unexpected"

if ((${count[UNSIGNED]:-0} + ${count[CORRUPT]:-0} + unexpected > 0)); then
    echo "# result: FAIL"
    exit 1
fi
echo "# result: OK"
