#!/usr/bin/env bats

setup() {
    local root
    root="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    WORK="$BATS_TEST_TMPDIR"
    mkdir "$WORK/bin" "$WORK/tree"
    ln -s "$root/mql" "$WORK/mql"
    ln -s "$root/lib" "$WORK/lib"
    printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/mountpoint"
    chmod +x "$WORK/bin/mountpoint"
    export PATH="$WORK/bin:$PATH"
    export MQL_BACKUP_DIR="$WORK"
    printf 'test content\n' > "$WORK/tree/file"
    printf 'other content\n' > "$WORK/tree/"$'name\nwith newline'
    ARCHIVE="$WORK/rootfs archive.tar.xz"
    tar -cJf "$ARCHIVE" -C "$WORK/tree" .
    sha256sum "$ARCHIVE" > "$ARCHIVE.sha256"
    printf 'tag: fixture\nentries: 3\n' > "$ARCHIVE.meta"
}

@test "archive verification accepts a valid archive without changing it or creating backup directories" {
    export MQL_ARCHIVE_DIR="$WORK/cold"
    before="$(sha256sum "$ARCHIVE" "$ARCHIVE.sha256" "$ARCHIVE.meta")"
    run "$WORK/mql" backup verify "${ARCHIVE##*/}"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Backup verified"* ]]
    [ "$(sha256sum "$ARCHIVE" "$ARCHIVE.sha256" "$ARCHIVE.meta")" = "$before" ]
    [ ! -e "$MQL_ARCHIVE_DIR" ]
}

@test "archive verification rejects truncated xz even with a matching checksum" {
    truncate -s -8 "$ARCHIVE"
    sha256sum "$ARCHIVE" > "$ARCHIVE.sha256"
    run "$WORK/mql" backup verify "$ARCHIVE"
    [ "$status" -ne 0 ]
    [[ "$output" == *"XZ integrity check failed"* ]]
}

@test "archive verification hashes the requested archive, not the sidecar's filename" {
    sha256sum "$WORK/tree/file" > "$ARCHIVE.sha256"
    run "$WORK/mql" backup verify "$ARCHIVE"
    [ "$status" -ne 0 ]
    [[ "$output" == *"SHA256 mismatch"* ]]
}

@test "archive verification rejects an incorrect entry count" {
    printf 'entries: 2\n' > "$ARCHIVE.meta"
    run "$WORK/mql" backup verify "$ARCHIVE"
    [ "$status" -ne 0 ]
    [[ "$output" == *"Entry count mismatch: expected 2, found 3"* ]]
}

@test "archive verification requires a checksum sidecar" {
    mv "$ARCHIVE.sha256" "$WORK/saved.sha256"
    run "$WORK/mql" backup verify "$ARCHIVE"
    [ "$status" -ne 0 ]
    [[ "$output" == *"Missing SHA256 sidecar"* ]]
}

@test "archive verification requires metadata" {
    mv "$ARCHIVE.meta" "$WORK/saved.meta"
    run "$WORK/mql" backup verify "$ARCHIVE"
    [ "$status" -ne 0 ]
    [[ "$output" == *"Missing archive metadata"* ]]
}

@test "archive verification refuses ambiguous entry counts" {
    printf 'entries: 3\nentries: 3\n' > "$ARCHIVE.meta"
    run "$WORK/mql" backup verify "$ARCHIVE"
    [ "$status" -ne 0 ]
    [[ "$output" == *"Invalid archive entry count"* ]]
}
