#!/usr/bin/env bats

setup() {
    command -v rpmspec >/dev/null || skip 'rpmspec unavailable'
    SPEC="$BATS_TEST_DIRNAME/fixtures/specs/maqui-upgrade-probe.spec"
}

@test "the probe version, source and build directory follow --define probe_version" {
    for v in 1 2; do
        run env LC_ALL=C rpmspec -P --define "probe_version $v" "$SPEC"
        [ "$status" -eq 0 ]
        [[ "$output" == *"Version: $v"* ]]
        [[ "$output" == *"Source0: maqui-upgrade-probe-$v.tar.gz"* ]]
        [[ "$output" == *"cd 'maqui-upgrade-probe-$v'"* ]]
    done
}

@test "version 1 is the default" {
    run env LC_ALL=C rpmspec -q --qf '%{VERSION}\n' "$SPEC"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = 1 ]
}
