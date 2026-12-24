#!/usr/bin/env bats

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$ROOT/scripts/batch-sign-rpms.sh"
    SK="$ROOT/tests/fixtures/sign-key"
    RS="$ROOT/tests/fixtures/repo-sig"
    W="$BATS_TEST_TMPDIR"
    mkdir -p "$W/bin" "$W/cfg" "$W/repo/26.4/x86_64/stable" "$W/signed" "$W/home"
    ln -s "$SK/stub-gpg" "$W/bin/gpg"
    ln -s "$SK/stub-rpmsign" "$W/bin/rpmsign"
    ln -s "$SK/stub-rsync" "$W/bin/rsync"
    ln -s "$RS/stub-rpm" "$W/bin/rpm"
    ln -s "$RS/stub-rpm" "$W/bin/rpmkeys"
    export REPO_SIG_FIXTURES="$RS" STUB_SIGNED_DIR="$W/signed"
    export STUB_LOG="$W/rpm-calls" STUB_GPG_LOG="$W/gpg-calls" STUB_SIGN_LOG="$W/sign-calls" STUB_RSYNC_LOG="$W/rsync-calls"
    : >"$STUB_LOG"; : >"$STUB_GPG_LOG"; : >"$STUB_SIGN_LOG"; : >"$STUB_RSYNC_LOG"
    export STUB_GPG_COLONS="$SK/good.colons"
    SUBKEY=CEB0F95EC404AC47B0A9CF8FC5A7ED7CA0A2E623
    MAQUI_WORK_DIR="$W/maqui-work"
    export MAQUI_WORK_DIR
    unset MAQUI_KEEP_WORK MQL_SIGN_FINGERPRINT MQL_SIGN_GNUPGHOME MQL_SIGN_REPO MQL_SIGN_STAGING MAQUI_WORK_DIR_SAVED
}

add_rpm() {
    : >"$W/repo/26.4/x86_64/stable/$1.rpm"
}

sign_remote() {
    run env PATH="$W/bin:$PATH" MQL_PROJECT_ROOT="$W/cfg" \
        MQL_SIGN_FINGERPRINT="$SUBKEY" MQL_SIGN_REPO="builder.example.invalid:$W/repo/26.4" \
        "$@" "$SCRIPT"
}

@test "the base work directory is created with mode 0700" {
    run env MAQUI_WORK_DIR="$W/base" bash -c 'source "$1"; stat -c %a "$MAQUI_WORK_DIR"' _ "$ROOT/scripts/lib/maqui-work.sh"
    [ "$status" -eq 0 ]
    [ "$output" = "700" ]
    [ -d "$W/base/sign" ] && [ -d "$W/base/keyrings" ] && [ -d "$W/base/candidates" ]
}

@test "the base defaults to XDG_CACHE_HOME/maqui, then HOME/.cache/maqui" {
    run env -u MAQUI_WORK_DIR HOME="$W/home" XDG_CACHE_HOME="$W/cache" bash -c 'source "$1"; printf "%s\n" "$MAQUI_WORK_DIR"' _ "$ROOT/scripts/lib/maqui-work.sh"
    [ "$status" -eq 0 ]
    [ "$output" = "$W/cache/maqui" ]
    run env -u MAQUI_WORK_DIR -u XDG_CACHE_HOME HOME="$W/home" bash -c 'source "$1"; printf "%s\n" "$MAQUI_WORK_DIR"' _ "$ROOT/scripts/lib/maqui-work.sh"
    [ "$status" -eq 0 ]
    [ "$output" = "$W/home/.cache/maqui" ]
}

@test "a remote pull stages RPMs under MAQUI_WORK_DIR/sign, not in HOME" {
    add_rpm signed-one
    add_rpm unsigned
    sign_remote MAQUI_KEEP_WORK=1 HOME="$W/home"
    [ "$status" -eq 0 ]
    run find "$MAQUI_WORK_DIR/sign" -mindepth 1 -maxdepth 1 -type d
    [ "$status" -eq 0 ]
    [ "$(wc -l <<<"$output")" -eq 1 ]
    case "$output" in "$MAQUI_WORK_DIR"/*) ;; *) false ;; esac
    [ -z "$(find "$W/home" -mindepth 1 -maxdepth 1 -print -quit)" ]
}

@test "the per-run staging is removed on success" {
    add_rpm signed-one
    add_rpm unsigned
    sign_remote HOME="$W/home"
    [ "$status" -eq 0 ]
    [ -z "$(find "$MAQUI_WORK_DIR/sign" -mindepth 1 -print -quit)" ]
}

@test "the per-run staging is removed on failure" {
    add_rpm unsigned
    sign_remote STUB_SIGN_FAIL=1 HOME="$W/home"
    [ "$status" -ne 0 ]
    [ -z "$(find "$MAQUI_WORK_DIR/sign" -mindepth 1 -print -quit)" ]
}

@test "MAQUI_KEEP_WORK=1 keeps the per-run staging" {
    add_rpm unsigned
    sign_remote MAQUI_KEEP_WORK=1 STUB_SIGN_FAIL=1 HOME="$W/home"
    [ "$status" -ne 0 ]
    [ -n "$(find "$MAQUI_WORK_DIR/sign" -mindepth 1 -print -quit)" ]
}

@test "the cleanup guard removes only paths under the base directory" {
    local outside="$W/outside"
    mkdir -p "$outside"
    : >"$outside/marker"
    run env MAQUI_WORK_DIR="$MAQUI_WORK_DIR" OUTSIDE="$outside" bash -c '
        source "$1"
        mkdir -p "$MAQUI_WORK_DIR/sign/inside"
        MAQUI_TEMP_DIRS=("$MAQUI_WORK_DIR/sign/inside" "$OUTSIDE")
        maqui_cleanup
        [[ -e "$MAQUI_WORK_DIR/sign/inside" ]] && exit 10
        [[ -e "$OUTSIDE/marker" ]] || exit 11
    ' _ "$ROOT/scripts/lib/maqui-work.sh"
    [ "$status" -eq 0 ]
}

@test "MAQUI_KEEP_WORK=1 disables the cleanup trap" {
    run env MAQUI_WORK_DIR="$MAQUI_WORK_DIR" MAQUI_KEEP_WORK=1 bash -c '
        source "$1"
        mkdir -p "$MAQUI_WORK_DIR/sign/kept"
        MAQUI_TEMP_DIRS=("$MAQUI_WORK_DIR/sign/kept")
        maqui_cleanup
        [[ -d "$MAQUI_WORK_DIR/sign/kept" ]]
    ' _ "$ROOT/scripts/lib/maqui-work.sh"
    [ "$status" -eq 0 ]
}

@test "the report lists legacy directories, prints rm, and marks the keep list" {
    local home="$W/home" report="$ROOT/scripts/maqui-work-report.sh"
    mkdir -p "$home/maqui-sign-staging" "$home/maqui-sign-staging.AbC123" \
        "$home/kr-rpm-abc" "$home/maqui-sign-compat.XyZ" \
        "$home/maqui-console-candidate.QWERTY" "$home/maqui-console-candidate.Jecj206V" \
        "$home/.gnupg-maqui-old" "$home/unrelated"
    : >"$home/RPM-GPG-KEY-maquilinux"
    run "$report" "$home"
    [ "$status" -eq 0 ]
    [[ "$output" == *"[KEEP] $home/maqui-sign-staging "* ]]
    [[ "$output" == *"[KEEP] $home/maqui-console-candidate.Jecj206V"* ]]
    [[ "$output" == *"[KEEP] $home/.gnupg-maqui-old"* ]]
    [[ "$output" == *"[KEEP] $home/RPM-GPG-KEY-maquilinux"* ]]
    [[ "$output" == *"[RM]   $home/maqui-sign-staging.AbC123"* ]]
    [[ "$output" == *"[RM]   $home/kr-rpm-abc"* ]]
    [[ "$output" == *"[RM]   $home/maqui-sign-compat.XyZ"* ]]
    [[ "$output" == *"[RM]   $home/maqui-console-candidate.QWERTY"* ]]
    [[ "$output" == *"rm -rf -- $home/maqui-sign-staging.AbC123"* ]]
    [[ "$output" != *"$home/unrelated"* ]]
    [ -d "$home/maqui-sign-staging.AbC123" ]
    [ -d "$home/kr-rpm-abc" ]
}

@test "the report deletes nothing and refuses a missing root" {
    local home="$W/home"
    mkdir -p "$home/kr-keep"
    run "$ROOT/scripts/maqui-work-report.sh" "$home"
    [ "$status" -eq 0 ]
    [ -d "$home/kr-keep" ]
    run "$ROOT/scripts/maqui-work-report.sh" "$W/absent"
    [ "$status" -eq 2 ]
}

@test "a pre-existing legacy directory in HOME is never removed" {
    local legacy="$W/home/maqui-sign-staging.KeepMe"
    mkdir -p "$legacy"
    : >"$legacy/keep.txt"
    add_rpm unsigned
    sign_remote HOME="$W/home"
    [ "$status" -eq 0 ]
    [ -e "$legacy/keep.txt" ]
}