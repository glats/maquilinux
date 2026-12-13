#!/usr/bin/env bats

setup() {
    repo="$BATS_TEST_TMPDIR/repo"
    mkdir -p "$repo"/{scripts,lib,SPECS,SOURCES,bin}
    cp "$BATS_TEST_DIRNAME/../scripts/fetch-spec-sources.sh" "$repo/scripts/"
    cp "$BATS_TEST_DIRNAME/../lib/common.sh" "$repo/lib/"
    export CURL_CALLS="$repo/curl.calls"
    export PATH="$repo/bin:$PATH"
    cat > "$repo/bin/curl" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$CURL_CALLS"
while (( $# )); do
    if [[ $1 == -o ]]; then
        printf 'downloaded\n' > "$2"
        exit
    fi
    shift
done
exit 1
EOF
    chmod +x "$repo/bin/curl"
    cat > "$repo/SPECS/fixture.spec" <<'EOF'
Name: fixture
Version: 1
Release: 1
Summary: Fixture
License: MIT
EOF
}

@test "a downloaded source and a present local source are accepted" {
    printf 'Source0: https://example.invalid/fixture.tar.xz\nSource1: fixture.conf\n' >> "$repo/SPECS/fixture.spec"
    touch "$repo/SOURCES/fixture.conf"
    run "$repo/scripts/fetch-spec-sources.sh" fixture
    [ "$status" -eq 0 ]
    [[ "$output" == *'Local source present: fixture.conf'* ]]
    [ "$(< "$repo/SOURCES/fixture.tar.xz")" = downloaded ]
}

@test "a missing local source fails with its filename" {
    printf 'Source0: fixture.conf\n' >> "$repo/SPECS/fixture.spec"
    run "$repo/scripts/fetch-spec-sources.sh" fixture
    [ "$status" -eq 1 ]
    [[ "$output" == *'Local source missing: fixture.conf'* ]]
    [ ! -e "$CURL_CALLS" ]
}

@test "an existing URL source is not downloaded again" {
    printf 'Source0: https://example.invalid/fixture.tar.xz\n' >> "$repo/SPECS/fixture.spec"
    printf 'existing\n' > "$repo/SOURCES/fixture.tar.xz"
    run "$repo/scripts/fetch-spec-sources.sh" fixture
    [ "$status" -eq 0 ]
    [ ! -e "$CURL_CALLS" ]
    [ "$(< "$repo/SOURCES/fixture.tar.xz")" = existing ]
}
