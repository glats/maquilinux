#!/usr/bin/env bats
# Tests for docs/support-matrix.md: the official support matrix document.
#
# Verifies the document exists, states the four scope rows correctly,
# links real repository paths, claims no unrun qualification, and
# passes mql lint docs.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    DOC="$ROOT/docs/support-matrix.md"
    VM_INSTALL="$ROOT/scripts/vm-install.sh"
    ANSWERS_ROOT="$ROOT/tests/fixtures/answers"
}

@test "the support matrix document exists" {
    [ -f "$DOC" ]
}

@test "the document states x86_64 with BIOS and UEFI without Secure Boot" {
    grep -qi "x86_64" "$DOC" || { echo "missing x86_64"; return 1; }
    grep -qi "bios" "$DOC" || { echo "missing BIOS"; return 1; }
    grep -qi "uefi" "$DOC" || { echo "missing UEFI"; return 1; }
    grep -qi "secure boot" "$DOC" || { echo "missing Secure Boot mention"; return 1; }
}

@test "the document states QEMU/KVM virtio, AHCI, NVMe" {
    grep -qi "qemu" "$DOC" || { echo "missing QEMU"; return 1; }
    grep -qi "kvm" "$DOC" || { echo "missing KVM"; return 1; }
    grep -qi "virtio" "$DOC" || { echo "missing virtio"; return 1; }
    grep -qi "ahci" "$DOC" || { echo "missing AHCI"; return 1; }
    grep -qi "nvme" "$DOC" || { echo "missing NVMe"; return 1; }
}

@test "the document states bare metal is unqualified until a named profile passes R2.6" {
    grep -qi "bare metal" "$DOC" || { echo "missing bare metal"; return 1; }
    grep -qi "unqualified" "$DOC" || { echo "missing unqualified"; return 1; }
    grep -qi "r2.6" "$DOC" || { echo "missing R2.6"; return 1; }
    grep -qi "install matrix" "$DOC" || { echo "missing install matrix"; return 1; }
}

@test "the document states i686 is multilib only, no installer" {
    grep -qi "i686" "$DOC" || { echo "missing i686"; return 1; }
    grep -qi "multilib" "$DOC" || { echo "missing multilib"; return 1; }
    grep -qi "no installer" "$DOC" || { echo "missing 'no installer'"; return 1; }
}

@test "the document states derivative/fork support per PORTING.md" {
    grep -qi "derivative" "$DOC" || { echo "missing derivative"; return 1; }
    grep -qi "fork" "$DOC" || { echo "missing fork"; return 1; }
    grep -q "PORTING.md" "$DOC" || { echo "missing PORTING.md link"; return 1; }
}

@test "the document links scripts/vm-install.sh" {
    grep -q "scripts/vm-install.sh" "$DOC" || { echo "missing scripts/vm-install.sh link"; return 1; }
    [ -f "$VM_INSTALL" ]
}

@test "the document links tests/fixtures/answers for bios/uefi ext4/btrfs plain/luks" {
    for fw in bios uefi; do
        for fs in ext4 btrfs; do
            for enc in plain luks; do
                local rel="tests/fixtures/answers/${fw}-${fs}-${enc}/"
                local dir="$ANSWERS_ROOT/${fw}-${fs}-${enc}"
                [ -d "$dir" ] || { echo "missing fixture: $dir"; return 1; }
                grep -q "$rel" "$DOC" || { echo "missing link to $rel in doc"; return 1; }
            done
        done
    done
}

@test "the document notes thinkcentre USB disk labelled maquilinux is backup media, never an install target" {
    grep -qi "thinkcentre" "$DOC" || { echo "missing thinkcentre"; return 1; }
    grep -qi "maquilinux" "$DOC" || { echo "missing maquilinux label"; return 1; }
    grep -qi "backup" "$DOC" || { echo "missing backup"; return 1; }
    grep -qi "never.*install\|not.*install\|never.*target\|not.*target" "$DOC" || { echo "missing 'never install target'"; return 1; }
}

@test "the document claims no unrun qualification" {
    grep -qi "unrun\|not.*run\|not.*qualif\|never.*qualif" "$DOC" || { echo "missing unrun qualification claim"; return 1; }
}

# is_repo_path <token> -- exit 0 when a backticked token names a repository
# path this test must verify exists. Globs and <placeholders> are exempt.
is_repo_path() {
    local token="$1"
    case "$token" in
        *[\*\?\[\]\<\>\$\{\}]*) return 1 ;;
    esac
    case "$token" in
        mql|mql.conf) return 0 ;;
        lib/*|scripts/*|docs/*|agent_docs/*|.github/*|tests/*|SPECS/*|SOURCES/*|odd/*|images/*) return 0 ;;
        *) return 1 ;;
    esac
}

@test "every repository path the document cites in backticks exists" {
    [ -f "$DOC" ] || { echo "missing document: docs/support-matrix.md"; return 1; }
    local token missing=0
    while IFS= read -r token; do
        is_repo_path "$token" || continue
        if [ ! -e "$ROOT/$token" ]; then
            echo "cited but missing: $token" >&2
            missing=1
        fi
    done < <(grep -oE '\`[^\`]+\`' "$DOC" | sed -e 's/^\`//' -e 's/\`$//')
    [ "$missing" -eq 0 ]
}

@test "mql lint docs reports no violation for the document" {
    run "$ROOT/mql" lint docs "$DOC"
    [ "$status" -eq 0 ]
    [[ "$output" == *"0 violation(s)"* ]]
}