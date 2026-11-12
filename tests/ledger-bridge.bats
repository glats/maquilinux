#!/usr/bin/env bats
# Tests for the ledger bridge between Gas Town beads and the ODD documents
# (campaign ledger-bridge): docs/ledger-bridge.md must fix the authority
# split and the bead -> ODD task mapping rule, and the ODD documents must
# point at it instead of keeping a second execution ledger.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    BRIDGE="$ROOT/docs/ledger-bridge.md"
    ROADMAP="$ROOT/odd/roadmap.md"
    CHILD="$ROOT/odd/tasks/cli-mvp.md"
}

@test "the ledger bridge document exists" {
    [ -f "$BRIDGE" ]
}

@test "the bridge gives beads authority over execution state" {
    grep -qiE 'beads[^.]*authoritative for execution state' "$BRIDGE" || {
        echo "the bridge does not give beads authority over execution state"
        return 1
    }
}

@test "the bridge gives ODD authority over scope, acceptance and evidence" {
    grep -qiE 'ODD[^.]*authoritative for' "$BRIDGE" || {
        echo "the bridge does not give ODD authority over scope and evidence"
        return 1
    }
    for token in scope acceptance evidence; do
        grep -qiE "$token" "$BRIDGE" || {
            echo "the bridge never mentions $token"
            return 1
        }
    done
}

@test "the bridge keeps Engram mirrors as copies, not a ledger" {
    grep -qiE 'engram[^.]*not a ledger' "$BRIDGE" || {
        echo "the bridge does not say Engram mirrors are not a ledger"
        return 1
    }
}

@test "the bridge states the ODD task ID mapping rule" {
    grep -qF 'ODD: <feature>/<ID>' "$BRIDGE" || {
        echo "the bridge does not state the ODD: <feature>/<ID> mapping rule"
        return 1
    }
    grep -qF 'ODD: none' "$BRIDGE" || {
        echo "the bridge does not say how a bead without ODD work is marked"
        return 1
    }
}

@test "the bridge states the one-bead-to-one-task rule and its exception" {
    grep -qiE 'at most one ODD task' "$BRIDGE" || {
        echo "the bridge does not say a bead maps to at most one ODD task"
        return 1
    }
    grep -qiE 'several beads' "$BRIDGE" || {
        echo "the bridge does not allow several beads to serve one ODD task"
        return 1
    }
}

@test "the bridge states the conflict rule" {
    grep -qiE 'bead wins' "$BRIDGE" || {
        echo "the bridge does not say the bead wins execution-state conflicts"
        return 1
    }
    grep -qiE 'ODD wins' "$BRIDGE" || {
        echo "the bridge does not say ODD wins scope, acceptance and evidence conflicts"
        return 1
    }
}

@test "the bridge records the bead ID and branch when ODD evidence is written" {
    grep -qF 'gastown/<bead>' "$BRIDGE" || {
        echo "the bridge does not record the gastown/<bead> branch reference"
        return 1
    }
}

@test "the roadmap points execution state at beads and links the bridge" {
    grep -q 'docs/ledger-bridge.md' "$ROADMAP" || {
        echo "the roadmap does not link docs/ledger-bridge.md"
        return 1
    }
    table="$(awk '/^\| Read for \| Authoritative location \|/{f=1} f{print} f&&/^$/{exit}' "$ROADMAP")"
    printf '%s\n' "$table" | grep -qi 'bead' || {
        echo "the authoritative-location table does not point execution state at beads"
        return 1
    }
}

@test "the cli-mvp child links the bridge" {
    grep -q 'docs/ledger-bridge.md' "$CHILD" || {
        echo "odd/tasks/cli-mvp.md does not link docs/ledger-bridge.md"
        return 1
    }
}

@test "every relative markdown link in the bridge resolves" {
    dir="$(dirname "$BRIDGE")"
    links="$(grep -oE '\]\([^)]+\)' "$BRIDGE" | sed -E 's/^\]\(//; s/\)$//' || true)"
    [ -n "$links" ] || { echo "the bridge has no markdown links"; return 1; }
    for target in $links; do
        case "$target" in
            http://*|https://*|mailto:*|'#'*) continue ;;
        esac
        target="${target%%#*}"
        target="${target%%\?*}"
        [ -n "$target" ] || continue
        [ -e "$dir/$target" ] || {
            echo "unresolved link: $target"
            return 1
        }
    done
}

@test "the ODD documents keep their identifiers and history" {
    for id in L1 L6 CP01 CP32; do
        grep -qF "$id" "$ROADMAP" || { echo "the roadmap lost $id"; return 1; }
    done
    for id in T1 T9 L1 L43 E1 E29; do
        grep -qF "$id" "$CHILD" || { echo "odd/tasks/cli-mvp.md lost $id"; return 1; }
    done
}
