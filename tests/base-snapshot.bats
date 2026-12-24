#!/usr/bin/env bats

setup() {
    local root
    root="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    WORK="$BATS_TEST_TMPDIR"
    mkdir -p "$WORK/bin" "$WORK/rootfs/base" "$WORK/snapshots"
    ln -s "$root/mql" "$WORK/mql"
    ln -s "$root/lib" "$WORK/lib"
    export MQL_ROOTFS="$WORK/rootfs" MQL_SNAPSHOT_DIR="$WORK/snapshots"
    export REAL_CP="$(type -P cp)" REAL_STAT="$(type -P stat)" COPY_LOG="$WORK/copy.log"
    cat > "$WORK/bin/cp" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$COPY_LOG"
if [[ "$1" == -a && "$2" == "--reflink=always" ]]; then
    if [[ ${REFLINK_UNSUPPORTED:-} == 1 ]]; then
        printf "cp: failed to clone '%s' from '%s'\n" "$5" "$4" >&2
        exit 1
    fi
    shift 2
fi
[[ "$1" == -a ]] || exit 90
if [[ ${COPY_FAIL:-} == 1 ]]; then
    exit 1
fi
for arg; do
    case "$arg" in --) continue ;; *) last_two=("${last_two[1]}" "$arg") ;; esac
done
"$REAL_CP" -a -- "${last_two[0]}" "${last_two[1]}" || exit
if [[ ${COPY_DAMAGE:-} == 1 ]]; then
    printf 'corrupt\n' > "${last_two[1]}/file"
fi
EOF
    cat > "$WORK/bin/stat" <<'EOF'
#!/usr/bin/env bash
if [[ ${STAT_CROSS_DEVICE:-} == 1 && "${!#}" == "$MQL_SNAPSHOT_DIR" ]]; then
    echo simulated-other-device
else
    exec "$REAL_STAT" "$@"
fi
EOF
    printf '#!/usr/bin/env bash\necho 20260101-010101-000000000\n' > "$WORK/bin/date"
    printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/mountpoint"
    chmod +x "$WORK/bin/"*
    export PATH="$WORK/bin:$PATH"
    export MQL_SNAPSHOT_NO_ELEVATE=1
    printf 'payload\n' > "$MQL_ROOTFS/base/file"
    ln "$MQL_ROOTFS/base/file" "$MQL_ROOTFS/base/hard-link"
    ln -s file "$MQL_ROOTFS/base/symlink"
    chmod 644 "$MQL_ROOTFS/base/file"
    NAME=20260101-010101-000000000-fixture
    SNAPSHOT="$MQL_SNAPSHOT_DIR/$NAME"
}

snapshot() {
    "$WORK/mql" backup snapshot "$@"
}

fixture_snapshot() {
    snapshot create fixture
}

@test "a symlinked base is captured as a real tree" {
    mv "$MQL_ROOTFS/base" "$MQL_SNAPSHOT_DIR/historical"
    ln -s "$MQL_SNAPSHOT_DIR/historical" "$MQL_ROOTFS/base"
    run fixture_snapshot
    [ "$status" -eq 0 ]
    [ ! -L "$SNAPSHOT/base" ]
    [ "$(< "$SNAPSHOT/base/file")" = payload ]
    run snapshot verify "$NAME"
    [ "$status" -eq 0 ]
}

@test "base snapshot refuses a target nested inside the resolved source" {
    mv "$MQL_ROOTFS/base" "$MQL_SNAPSHOT_DIR/historical"
    ln -s "$MQL_SNAPSHOT_DIR/historical" "$MQL_ROOTFS/base"
    export MQL_SNAPSHOT_DIR="$MQL_ROOTFS/base/nested"
    mkdir "$MQL_SNAPSHOT_DIR"
    run fixture_snapshot
    [ "$status" -eq 1 ]
    [[ "$output" == *'outside the base tree'* ]]
    [ ! -e "$COPY_LOG" ]
}

@test "create-upper snapshots and verifies only the writable layer" {
    mkdir -p "$MQL_ROOTFS/layers/upper"
    printf 'overlay payload\n' > "$MQL_ROOTFS/layers/upper/file"
    run snapshot create-upper fixture
    [ "$status" -eq 0 ]
    [ ! -e "$SNAPSHOT/base" ]
    [ "$(< "$SNAPSHOT/upper/file")" = 'overlay payload' ]
    run snapshot verify "$NAME"
    [ "$status" -eq 0 ]
}

@test "create-upper refuses a missing writable layer" {
    run snapshot create-upper fixture
    [ "$status" -eq 1 ]
    [[ "$output" == *'layers/upper'* ]]
    [ ! -e "$COPY_LOG" ]
}

@test "verification rejects a snapshot holding both kinds of tree" {
    fixture_snapshot
    mkdir "$SNAPSHOT/upper"
    run snapshot verify "$NAME"
    [ "$status" -eq 1 ]
    [[ "$output" == *'Snapshot holds no single tree'* ]]
}

@test "verification rejects a snapshot without a tree" {
    mkdir "$SNAPSHOT"
    run snapshot verify "$NAME"
    [ "$status" -eq 1 ]
    [[ "$output" == *'Snapshot holds no single tree'* ]]
}

@test "snapshot creation uses reflinks and publishes only a verified complete tree" {
    mkdir "$MQL_ROOTFS/base/dir"
    printf 'line break in filename\n' > "$MQL_ROOTFS/base/dir/"$'new\nline'
    run fixture_snapshot
    [ "$status" -eq 0 ]
    [ -f "$SNAPSHOT/manifest.jsonl" ]
    [ ! -e "$SNAPSHOT.partial" ]
    [ "$SNAPSHOT/base/file" -ef "$SNAPSHOT/base/hard-link" ]
    [ "$(readlink "$SNAPSHOT/base/symlink")" = file ]
    run snapshot verify "$NAME"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Snapshot verified"* ]]
}

@test "snapshot creation refuses an unset target and never calls cp" {
    unset MQL_SNAPSHOT_DIR
    run fixture_snapshot
    [ "$status" -ne 0 ]
    [[ "$output" == *"MQL_SNAPSHOT_DIR is not set"* ]]
    [ ! -e "$COPY_LOG" ]
}

@test "snapshot creation refuses a target on a different device before copying" {
    export STAT_CROSS_DEVICE=1
    run fixture_snapshot
    [ "$status" -ne 0 ]
    [[ "$output" == *"same filesystem"* ]]
    [ ! -e "$COPY_LOG" ]
    [ ! -e "$SNAPSHOT.partial" ]
}

@test "snapshot creation stops once when the copy itself fails" {
    export COPY_FAIL=1
    run fixture_snapshot
    [ "$status" -ne 0 ]
    [[ "$output" == *"Snapshot copy failed"* ]]
    [ ! -e "$SNAPSHOT" ]
    [ -d "$SNAPSHOT.partial" ]
}

@test "an unsupported reflink is detected once by a probe, not per file" {
    export REFLINK_UNSUPPORTED=1
    run fixture_snapshot
    [ "$status" -eq 0 ]
    [[ "$output" == *"Reflink is unsupported on this filesystem"* ]]
    [[ "$output" != *"failed to clone"* ]]
    [ "$(grep -c 'reflink=always' "$COPY_LOG")" -eq 1 ]
    [ "$(grep -c 'reflink=never' "$COPY_LOG")" -eq 1 ]
}

@test "a plain-copy snapshot still verifies against the manifest" {
    export REFLINK_UNSUPPORTED=1
    run snapshot create fixture
    [ "$status" -eq 0 ]
    [ "$(< "$SNAPSHOT/base/file")" = payload ]
    run snapshot verify "$NAME"
    [ "$status" -eq 0 ]
}

@test "snapshot creation refuses when free space cannot hold the tree" {
    cat > "$WORK/bin/du" <<'EOF'
#!/usr/bin/env bash
printf '999999999999\n'
EOF
    cat > "$WORK/bin/df" <<'EOF'
#!/usr/bin/env bash
printf 'Filesystem 1-blocks Used Available Use%% Mounted\n'
printf '/dev/stub 1 1 1024 1%% /stub\n'
EOF
    chmod +x "$WORK/bin/du" "$WORK/bin/df"
    run fixture_snapshot
    [ "$status" -ne 0 ]
    [[ "$output" == *"Not enough space"* ]]
    [ ! -e "$SNAPSHOT" ]
}

@test "snapshot creation rejects a copy that differs from the base" {
    export COPY_DAMAGE=1
    run fixture_snapshot
    [ "$status" -ne 0 ]
    [[ "$output" == *"sha256 mismatch"* ]]
    [ ! -e "$SNAPSHOT" ]
    [ -d "$SNAPSHOT.partial" ]
}

@test "snapshot creation does not modify an existing snapshot on collision" {
    mkdir "$SNAPSHOT"
    printf 'sentinel\n' > "$SNAPSHOT/keep"
    run fixture_snapshot
    [ "$status" -ne 0 ]
    [[ "$output" == *"Snapshot already exists"* ]]
    [ ! -e "$COPY_LOG" ]
    [ "$(< "$SNAPSHOT/keep")" = sentinel ]
}

@test "snapshot creation leaves an existing partial snapshot alone" {
    mkdir "$SNAPSHOT.partial"
    printf 'sentinel\n' > "$SNAPSHOT.partial/keep"
    run fixture_snapshot
    [ "$status" -ne 0 ]
    [[ "$output" == *"Snapshot already exists"* ]]
    [ ! -e "$COPY_LOG" ]
    [ "$(< "$SNAPSHOT.partial/keep")" = sentinel ]
}

@test "snapshot verification refuses a missing manifest" {
    mkdir -p "$SNAPSHOT/base"
    run snapshot verify "$NAME"
    [ "$status" -ne 0 ]
    [[ "$output" == *"Missing snapshot manifest"* ]]
}

@test "snapshot verification refuses a missing entry" {
    fixture_snapshot
    mv "$SNAPSHOT/base/symlink" "$WORK/saved-link"
    run snapshot verify "$NAME"
    [ "$status" -ne 0 ]
    [[ "$output" == *"Missing snapshot entry"*symlink* ]]
}

@test "snapshot verification refuses an extra entry" {
    fixture_snapshot
    touch "$SNAPSHOT/base/extra"
    run snapshot verify "$NAME"
    [ "$status" -ne 0 ]
    [[ "$output" == *"Extra snapshot entry"*extra* ]]
}

@test "snapshot verification detects changed file content after publication" {
    fixture_snapshot
    printf 'changed\n' > "$SNAPSHOT/base/file"
    run snapshot verify "$NAME"
    [ "$status" -ne 0 ]
    [[ "$output" == *"sha256 mismatch"*file* ]]
}

@test "snapshot verification detects changed mode" {
    fixture_snapshot
    chmod 600 "$SNAPSHOT/base/file"
    run snapshot verify "$NAME"
    [ "$status" -ne 0 ]
    [[ "$output" == *"mode mismatch"*file* ]]
}

@test "snapshot verification detects a broken hard-link group with intact content" {
    fixture_snapshot
    "$REAL_CP" -a "$SNAPSHOT/base/file" "$WORK/unlinked"
    mv "$WORK/unlinked" "$SNAPSHOT/base/hard-link"
    run snapshot verify "$NAME"
    [ "$status" -ne 0 ]
    [[ "$output" == *"hardlink mismatch"*hard-link* ]]
}

@test "snapshot verification detects changed symlink targets without following them" {
    fixture_snapshot
    ln -sfn /nonexistent "$SNAPSHOT/base/symlink"
    run snapshot verify "$NAME"
    [ "$status" -ne 0 ]
    [[ "$output" == *"target mismatch"*symlink* ]]
}

@test "snapshot verification detects changed xattrs" {
    fixture_snapshot
    python3 -I -c 'import os, sys; os.setxattr(sys.argv[1], "user.fixture", b"changed")' "$SNAPSHOT/base/file"
    run snapshot verify "$NAME"
    [ "$status" -ne 0 ]
    [[ "$output" == *"xattrs mismatch"*file* ]]
}

@test "snapshot verification checks numeric ownership from the manifest" {
    mkdir -m 755 -p "$SNAPSHOT/base"
    local actual_uid expected_uid=0
    actual_uid="$(id -u)"
    if [ "$actual_uid" -eq 0 ]; then
        expected_uid=65534
    fi
    printf '{"path":".","type":"directory","mode":"0755","uid":%s,"gid":%s,"xattrs":"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"}\n' \
        "$expected_uid" "$(id -g)" > "$SNAPSHOT/manifest.jsonl"
    run snapshot verify "$NAME"
    [ "$status" -ne 0 ]
    [[ "$output" == *"uid mismatch"* ]]
}

@test "snapshot verification refuses a regular file in place of a manifest device node" {
    mkdir -m 755 -p "$SNAPSHOT/base"
    touch "$SNAPSHOT/base/device"
    cat > "$SNAPSHOT/manifest.jsonl" <<EOF
{"path":".","type":"directory","mode":"0755","uid":$(id -u),"gid":$(id -g),"xattrs":"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"}
{"path":"device","type":"character-device","mode":"0644","uid":0,"gid":0,"major":1,"minor":3,"hardlink":"device","xattrs":"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"}
EOF
    run snapshot verify "$NAME"
    [ "$status" -ne 0 ]
    [[ "$output" == *"type mismatch"*device* ]]
}
