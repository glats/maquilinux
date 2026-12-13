#!/usr/bin/env bats
# Tests for lib/arch.sh: the architecture table is the single source of truth
# for the GNU triplet, the multilib partner, the repository directory, the
# QEMU system binary and the supported firmware.
#
# The values are checked against the repository instead of against a second
# copy of them: the foreign-triplet map is read from lib/lint.sh and the
# repository directories and the QEMU binary are read from lib/repo.sh and
# lib/vm.sh.

# The fork rows are exported per test on purpose: every bats test runs in its
# own subshell, so the extra rows never leak into the official ones.
# shellcheck disable=SC2030,SC2031

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    if [ ! -f "$ROOT/lib/arch.sh" ]; then
        echo "lib/arch.sh is missing" >&2
        return 1
    fi
    # shellcheck source=/dev/null
    source "$ROOT/lib/arch.sh"
}

# lint_foreign_triplets <arch>
# The triplets lib/lint.sh treats as foreign for <arch>. The lint takes
# them from the table of lib/arch.sh, so they are read from the lint
# itself and not from a second hard-coded copy.
lint_foreign_triplets() {
    MQL_PROJECT_ROOT="$ROOT" bash -c 'source "$1"; lint_foreign_triplets "$2"' _ "$ROOT/lib/lint.sh" "$1"
}

# repo_dirs_from_repo_sh: the repository directories lib/repo.sh updates.
repo_dirs_from_repo_sh() {
    local work="$BATS_TEST_TMPDIR/repo-sandbox" dir
    mkdir -p "$work/RPMS" "$work/bin"
    ln -sfn "$ROOT/lib" "$work/lib"
    while IFS= read -r dir; do
        mkdir -p "$work/RPMS/$(arch_repo_dir "$dir")"
    done < <(arch_list)
    mkdir -p "$work/RPMS/noarch"
    printf '#!/usr/bin/env bash\nprintf "CR:%%s\\n" "${!#}"\n' > "$work/bin/createrepo_c"
    chmod +x "$work/bin/createrepo_c"
    PATH="$work/bin:$PATH" MQL_PROJECT_ROOT="$work" bash -c 'source "$1/lib/repo.sh" && mql_repo_update all' _ "$work" 2>/dev/null | grep "^CR:" | sed "s/^CR://" |
        awk -F/ '$NF != "noarch" {print $NF}' | sort -u
}

# qemu_from_vm_sh: the QEMU system binary lib/vm.sh boots.
qemu_from_vm_sh() {
    grep -oE 'qemu-system-[a-z0-9_]+' "$ROOT/lib/vm.sh" | head -1
}

# table_repo_dirs: the repository directories the table declares.
table_repo_dirs() {
    local a
    while IFS= read -r a; do
        arch_repo_dir "$a"
    done < <(arch_list) | sort -u
}

# ---------------------------------------------------------------------------
# The table itself
# ---------------------------------------------------------------------------

@test "the official architectures are listed in table order" {
    run arch_list
    [ "$status" -eq 0 ]
    [ "$output" = "$(printf 'x86_64\ni686')" ]
}

@test "the x86_64 row holds the x86_64 facts" {
    run arch_triplet x86_64
    [ "$status" -eq 0 ]
    [ "$output" = "x86_64-linux-gnu" ]

    run arch_multilib_partner x86_64
    [ "$status" -eq 0 ]
    [ "$output" = "i686" ]

    run arch_repo_dir x86_64
    [ "$status" -eq 0 ]
    [ "$output" = "x86_64" ]

    run arch_qemu_system x86_64
    [ "$status" -eq 0 ]
    [ "$output" = "qemu-system-x86_64" ]

    run arch_firmware x86_64
    [ "$status" -eq 0 ]
    [ "$output" = "bios uefi" ]
}

@test "the i686 row holds the i686 facts" {
    run arch_triplet i686
    [ "$status" -eq 0 ]
    [ "$output" = "i386-linux-gnu" ]

    run arch_multilib_partner i686
    [ "$status" -eq 0 ]
    [ "$output" = "x86_64" ]

    run arch_repo_dir i686
    [ "$status" -eq 0 ]
    [ "$output" = "i686" ]

    run arch_qemu_system i686
    [ "$status" -eq 0 ]
    [ "$output" = "qemu-system-i386" ]

    run arch_firmware i686
    [ "$status" -eq 0 ]
    [ "$output" = "bios" ]
}

@test "the x86_64 row holds the library directory and the loader" {
    run arch_lib_dir x86_64
    [ "$status" -eq 0 ]
    [ "$output" = "lib64" ]

    run arch_loader x86_64
    [ "$status" -eq 0 ]
    [ "$output" = "/lib64/ld-linux-x86-64.so.2" ]
}

@test "the i686 row holds the library directory and the loader" {
    run arch_lib_dir i686
    [ "$status" -eq 0 ]
    [ "$output" = "lib" ]

    run arch_loader i686
    [ "$status" -eq 0 ]
    [ "$output" = "/lib/ld-linux.so.2" ]
}

@test "the multilib library directories are the ones of the distribution" {
    run arch_multilib_lib_dir 64
    [ "$status" -eq 0 ]
    [ "$output" = "lib64" ]

    run arch_multilib_lib_dir 32
    [ "$status" -eq 0 ]
    [ "$output" = "lib32" ]

    run arch_multilib_lib_dir 16
    [ "$status" -eq 2 ]
}

# ---------------------------------------------------------------------------
# The i386 alias
# ---------------------------------------------------------------------------

@test "i386 is an alias of i686" {
    run arch_canonical i386
    [ "$status" -eq 0 ]
    [ "$output" = "i686" ]

    run arch_canonical i686
    [ "$status" -eq 0 ]
    [ "$output" = "i686" ]

    run arch_canonical x86_64
    [ "$status" -eq 0 ]
    [ "$output" = "x86_64" ]
}

@test "the alias is accepted by every getter" {
    run arch_is_known i386
    [ "$status" -eq 0 ]

    run arch_triplet i386
    [ "$status" -eq 0 ]
    [ "$output" = "i386-linux-gnu" ]

    run arch_multilib_partner i386
    [ "$status" -eq 0 ]
    [ "$output" = "x86_64" ]

    run arch_repo_dir i386
    [ "$status" -eq 0 ]
    [ "$output" = "i686" ]

    run arch_qemu_system i386
    [ "$status" -eq 0 ]
    [ "$output" = "qemu-system-i386" ]

    run arch_firmware i386
    [ "$status" -eq 0 ]
    [ "$output" = "bios" ]
}

@test "known architectures are recognized and unknown ones are not" {
    run arch_is_known x86_64
    [ "$status" -eq 0 ]

    run arch_is_known i686
    [ "$status" -eq 0 ]

    run arch_is_known i386
    [ "$status" -eq 0 ]

    run arch_is_known aarch64
    [ "$status" -eq 1 ]

    run arch_is_known ""
    [ "$status" -eq 1 ]

    run arch_is_known "x86_64 "
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Unknown architectures
# ---------------------------------------------------------------------------

@test "an unknown architecture is reported on stderr and returns 2" {
    run bash -c 'source "$1"; arch_canonical bogus' _ "$ROOT/lib/arch.sh"
    [ "$status" -eq 2 ]
    [ "$output" = "arch: unknown architecture: bogus" ]
}

@test "the unknown architecture message goes to stderr, not to stdout" {
    run bash -c 'source "$1"; arch_triplet bogus 2>/dev/null' _ "$ROOT/lib/arch.sh"
    [ "$status" -eq 2 ]
    [ -z "$output" ]

    run bash -c 'source "$1"; arch_triplet bogus 2>&1 1>/dev/null' _ "$ROOT/lib/arch.sh"
    [ "$status" -eq 2 ]
    [ "$output" = "arch: unknown architecture: bogus" ]
}

@test "every getter rejects an unknown architecture with status 2" {
    local getter
    for getter in arch_canonical arch_triplet arch_multilib_partner \
                  arch_repo_dir arch_qemu_system arch_firmware; do
        run bash -c 'source "$1"; "$2" bogus' _ "$ROOT/lib/arch.sh" "$getter"
        [ "$status" -eq 2 ]
        [ "$output" = "arch: unknown architecture: bogus" ]
    done
}

@test "a getter without an argument is an unknown architecture" {
    run bash -c 'source "$1"; arch_triplet' _ "$ROOT/lib/arch.sh"
    [ "$status" -eq 2 ]
    [ "$output" = "arch: unknown architecture: " ]
}

# ---------------------------------------------------------------------------
# Sourcing
# ---------------------------------------------------------------------------

@test "sourcing the table prints nothing" {
    run bash -c 'source "$1"' _ "$ROOT/lib/arch.sh"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "sourcing the table twice is harmless" {
    run bash -c 'source "$1"; source "$1"; arch_triplet x86_64' _ "$ROOT/lib/arch.sh"
    [ "$status" -eq 0 ]
    [ "$output" = "x86_64-linux-gnu" ]
}

@test "sourcing the table does not change the shell options of the caller" {
    run bash -c 'set +e +u +o pipefail
source "$1"
if [[ $- == *e* ]]; then echo "errexit on"; else echo "errexit off"; fi
if [[ $- == *u* ]]; then echo "nounset on"; else echo "nounset off"; fi' _ "$ROOT/lib/arch.sh"
    [ "$status" -eq 0 ]
    [ "$output" = "$(printf 'errexit off\nnounset off')" ]
}

@test "the table works under set -euo pipefail" {
    run bash -c 'set -euo pipefail; source "$1"; arch_triplet i686' _ "$ROOT/lib/arch.sh"
    [ "$status" -eq 0 ]
    [ "$output" = "i386-linux-gnu" ]
}

@test "the table reports an unknown architecture under set -euo pipefail" {
    run bash -c 'set -euo pipefail; source "$1"; arch_triplet bogus' _ "$ROOT/lib/arch.sh"
    [ "$status" -eq 2 ]
}

# ---------------------------------------------------------------------------
# Consistency with the rest of the repository
# ---------------------------------------------------------------------------

@test "the multilib partner is symmetric" {
    local a p
    while IFS= read -r a; do
        p="$(arch_multilib_partner "$a")"
        [ -n "$p" ] || continue
        [ "$(arch_multilib_partner "$p")" = "$a" ]
    done < <(arch_list)
}

@test "the triplets agree with the foreign-triplet map of lib/lint.sh" {
    local a p foreign
    while IFS= read -r a; do
        p="$(arch_multilib_partner "$a")"
        [ -n "$p" ] || continue
        foreign="$(lint_foreign_triplets "$a")"
        # the triplet of the multilib partner is a foreign one
        printf '%s\n' "$foreign" | grep -qxF "$(arch_triplet "$p")"
        # the triplet of the architecture itself is not
        ! printf '%s\n' "$foreign" | grep -qxF "$(arch_triplet "$a")"
    done < <(arch_list)
}

@test "the repository directories are the ones lib/repo.sh updates" {
    run repo_dirs_from_repo_sh
    [ "$status" -eq 0 ]
    [ -n "$output" ]
    local expected="$output"

    run table_repo_dirs
    [ "$status" -eq 0 ]
    [ "$output" = "$expected" ]
}

@test "the QEMU system binary is the one lib/vm.sh boots" {
    run qemu_from_vm_sh
    [ "$status" -eq 0 ]
    [ -n "$output" ]
    [ "$output" = "$(arch_qemu_system x86_64)" ]
}

@test "the repository directory of the 32 bit side is not renamed to i386" {
    run arch_repo_dir i686
    [ "$status" -eq 0 ]
    [ "$output" = "i686" ]
    [[ "$output" != *"i386"* ]]
}

# ---------------------------------------------------------------------------
# Fork architectures: one row is enough
# ---------------------------------------------------------------------------

@test "a fork architecture is one extra row" {
    export MQL_ARCH_EXTRA_ROWS='aarch64|aarch64-linux-gnu||aarch64|qemu-system-aarch64|bios uefi'

    run arch_list
    [ "$status" -eq 0 ]
    [ "$output" = "$(printf 'x86_64\ni686\naarch64')" ]

    run arch_is_known aarch64
    [ "$status" -eq 0 ]

    run arch_canonical aarch64
    [ "$status" -eq 0 ]
    [ "$output" = "aarch64" ]

    run arch_triplet aarch64
    [ "$status" -eq 0 ]
    [ "$output" = "aarch64-linux-gnu" ]

    run arch_repo_dir aarch64
    [ "$status" -eq 0 ]
    [ "$output" = "aarch64" ]

    run arch_qemu_system aarch64
    [ "$status" -eq 0 ]
    [ "$output" = "qemu-system-aarch64" ]

    run arch_firmware aarch64
    [ "$status" -eq 0 ]
    [ "$output" = "bios uefi" ]
}

@test "a fork architecture without a multilib partner has an empty partner" {
    export MQL_ARCH_EXTRA_ROWS='aarch64|aarch64-linux-gnu||aarch64|qemu-system-aarch64|bios uefi'

    run arch_multilib_partner aarch64
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "a fork architecture can pair with an official one" {
    export MQL_ARCH_EXTRA_ROWS='aarch64|aarch64-linux-gnu|x86_64|aarch64|qemu-system-aarch64|bios uefi'

    run arch_multilib_partner aarch64
    [ "$status" -eq 0 ]
    [ "$output" = "x86_64" ]
}

@test "the official rows are unchanged when a fork adds a row" {
    export MQL_ARCH_EXTRA_ROWS='aarch64|aarch64-linux-gnu||aarch64|qemu-system-aarch64|bios uefi'

    run arch_triplet x86_64
    [ "$status" -eq 0 ]
    [ "$output" = "x86_64-linux-gnu" ]

    run arch_triplet i686
    [ "$status" -eq 0 ]
    [ "$output" = "i386-linux-gnu" ]
}

@test "a fork architecture has its own library directory and loader" {
    export MQL_ARCH_EXTRA_ROWS='aarch64|aarch64-linux-gnu||aarch64|qemu-system-aarch64|bios uefi|lib64|/lib/ld-linux-aarch64.so.1'

    run arch_lib_dir aarch64
    [ "$status" -eq 0 ]
    [ "$output" = "lib64" ]

    run arch_loader aarch64
    [ "$status" -eq 0 ]
    [ "$output" = "/lib/ld-linux-aarch64.so.1" ]
}

@test "a row without a library directory and loader has none" {
    export MQL_ARCH_EXTRA_ROWS='aarch64|aarch64-linux-gnu||aarch64|qemu-system-aarch64|bios uefi'

    run arch_lib_dir aarch64
    [ "$status" -eq 0 ]
    [ -z "$output" ]

    run arch_loader aarch64
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}
