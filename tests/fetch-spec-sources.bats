#!/usr/bin/env bats

setup() {
    repo="$BATS_TEST_TMPDIR/repo"
    package="$repo/packages/fixture"
    mkdir -p "$repo"/{scripts,lib,bin} "$package/sources"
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
    cat > "$package/fixture.spec" <<'EOF'
Name: fixture
Version: 1
Release: 1
Summary: Fixture
License: MIT
EOF
}

@test "a downloaded source and a present local source are accepted" {
    printf 'Source0: https://example.invalid/fixture.tar.xz\nSource1: fixture.conf\n' >> "$package/fixture.spec"
    touch "$package/sources/fixture.conf"
    run "$repo/scripts/fetch-spec-sources.sh" fixture
    [ "$status" -eq 0 ]
    [[ "$output" == *'Local source present: fixture.conf'* ]]
    [ "$(< "$package/sources/fixture.tar.xz")" = downloaded ]
    [ ! -e "$repo/SOURCES" ]
}

@test "a missing local source fails with its filename" {
    printf 'Source0: fixture.conf\n' >> "$package/fixture.spec"
    run "$repo/scripts/fetch-spec-sources.sh" fixture
    [ "$status" -eq 1 ]
    [[ "$output" == *'Local source missing: fixture.conf'* ]]
    [ ! -e "$CURL_CALLS" ]
}

@test "an existing URL source is not downloaded again" {
    printf 'Source0: https://example.invalid/fixture.tar.xz\n' >> "$package/fixture.spec"
    printf 'existing\n' > "$package/sources/fixture.tar.xz"
    run "$repo/scripts/fetch-spec-sources.sh" fixture
    [ "$status" -eq 0 ]
    [ ! -e "$CURL_CALLS" ]
    [ "$(< "$package/sources/fixture.tar.xz")" = existing ]
}

@test "a regular cached download is copied into the package without aliases" {
    printf 'Source0: https://example.invalid/fixture.tar.xz\n' >> "$package/fixture.spec"
    printf 'Patch0: fixture.patch\n' >> "$package/fixture.spec"
    mkdir "$repo/SOURCES"
    printf 'cached\n' > "$repo/SOURCES/fixture.tar.xz"
    printf 'patch\n' > "$repo/SOURCES/fixture.patch"
    cd "$repo"
    run scripts/fetch-spec-sources.sh packages/fixture/fixture.spec
    [ "$status" -eq 0 ]
    [ ! -e "$CURL_CALLS" ]
    [ ! -L "$package/sources/fixture.tar.xz" ]
    cmp "$repo/SOURCES/fixture.tar.xz" "$package/sources/fixture.tar.xz"
    cmp "$repo/SOURCES/fixture.patch" "$package/sources/fixture.patch"
}
