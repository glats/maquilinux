#!/usr/bin/env bats
# Tests for the package layout path helpers in lib/common.sh.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    W="$BATS_TEST_TMPDIR"
    mkdir -p "$W/packages/alpha/sources" "$W/packages/beta" "$W/SPECS" "$W/SOURCES"
    printf 'Name: alpha\n' > "$W/packages/alpha/alpha.spec"
    printf 'Name: beta\n' > "$W/packages/beta/beta.spec"
    printf 'Name: gamma\n' > "$W/SPECS/gamma.spec"
    ln -s ../packages/alpha/alpha.spec "$W/SPECS/alpha.spec"
    printf 'alpha-source\n' > "$W/packages/alpha/sources/alpha.tar.gz"
    printf 'legacy-source\n' > "$W/SOURCES/legacy.tar.gz"
}

helper() {
    run bash -c 'source "$1/lib/common.sh"; shift; "$@"' _ "$ROOT" "$@"
}

@test "mql_spec_file prefers packages over the legacy alias" {
    helper mql_spec_file alpha "$W"
    [ "$status" -eq 0 ]
    [ "$output" = "$W/packages/alpha/alpha.spec" ]
}

@test "mql_spec_file falls back to SPECS for legacy-only specs" {
    helper mql_spec_file gamma "$W"
    [ "$status" -eq 0 ]
    [ "$output" = "$W/SPECS/gamma.spec" ]
}

@test "mql_spec_file returns nonzero for an unknown package" {
    helper mql_spec_file missing "$W"
    [ "$status" -ne 0 ]
}

@test "mql_resolve_spec accepts a package name and explicit paths" {
    helper mql_resolve_spec beta "$W"
    [ "$status" -eq 0 ]
    [ "$output" = "$W/packages/beta/beta.spec" ]
    helper mql_resolve_spec "$W/SPECS/gamma.spec" "$W"
    [ "$status" -eq 0 ]
    [ "$output" = "$W/SPECS/gamma.spec" ]
}

@test "mql_list_spec_files lists package specs first and hides legacy aliases" {
    helper mql_list_spec_files "$W"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "$W/packages/alpha/alpha.spec" ]
    [ "${lines[1]}" = "$W/packages/beta/beta.spec" ]
    [ "${lines[2]}" = "$W/SPECS/gamma.spec" ]
    [ "${#lines[@]}" -eq 3 ]
}

@test "only legacy specs use the shared cache as their source directory" {
    helper mql_package_sources_dir alpha "$W"
    [ "$status" -eq 0 ]
    [ "$output" = "$W/packages/alpha/sources" ]
    helper mql_package_sources_dir gamma "$W"
    [ "$output" = "$W/SOURCES" ]
    rm -r "$W/SPECS" "$W/SOURCES"
    helper mql_package_sources_dir beta "$W"
    [ "$status" -eq 0 ]
    [ "$output" = "$W/packages/beta/sources" ]
    helper mql_list_spec_files "$W"
    [ "${#lines[@]}" -eq 2 ]
}
