#!/usr/bin/env bats

setup() {
    local root
    root="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    WORK="$BATS_TEST_TMPDIR"
    mkdir -p "$WORK"/{bin,scripts,packages/{fixture,other},RPMS/x86_64,rootfs/base,rootfs/layers/upper,rootfs/layers/work,snapshots}
    ln -s "$root/mql" "$WORK/mql-real"
    cat > "$WORK/mql" <<'EOF'
#!/usr/bin/env bash
[[ "${1:-}" == chroot && "${2:-}" == --exec ]] && exit 0
BASH_ENV="$MQL_PROJECT_ROOT/snapshot-test-env" exec "$MQL_PROJECT_ROOT/mql-real" "$@"
EOF
    cat > "$WORK/snapshot-test-env" <<'EOF'
unset BASH_ENV
source "$MQL_PROJECT_ROOT/lib/common.sh"
find_sudo() { printf '%s\n' "$MQL_PROJECT_ROOT/bin/sudo"; }
EOF
    chmod +x "$WORK/mql"
    ln -s "$root/lib" "$WORK/lib"
    ln -s "$root/scripts/build-chain.sh" "$WORK/scripts/build-chain.sh"
    export MQL_PROJECT_ROOT="$WORK" MQL_ROOTFS="$WORK/rootfs" MQL_SNAPSHOT_DIR="$WORK/snapshots"
    export MQL_SNAPSHOT_REFLINK=always
    export MQL_SNAPSHOT_NO_ELEVATE=1
    export CALLS="$WORK/calls" REAL_CP="$(type -P cp)"
    : > "$CALLS"
    printf 'payload\n' > "$MQL_ROOTFS/layers/upper/file"
    touch "$WORK/packages/fixture/fixture.spec" "$WORK/packages/other/other.spec"
    cat > "$WORK/bin/cp" <<'EOF'
#!/usr/bin/env bash
[[ "$1" == -a && "$2" == --reflink=always && "$3" == -- ]] || exec "$REAL_CP" "$@"
name=${5#"$MQL_SNAPSHOT_DIR/20260101-010101-000000000-"}
tag=${name%.partial/upper}
printf '%s\n' "$tag" >> "$CALLS"
"$REAL_CP" -a -- "$4" "$5" || exit
if [[ "$tag" == "${CORRUPT_SNAPSHOT:-}" ]]; then
    printf 'corrupt\n' > "$5/file"
fi
EOF
    cat > "$WORK/bin/date" <<'EOF'
#!/usr/bin/env bash
if [[ "${1:-}" == +%Y%m%d-%H%M%S-%N ]]; then
    echo 20260101-010101-000000000
else
    exec "$REAL_DATE" "$@"
fi
EOF
    export REAL_DATE="$(type -P date)"
    cat > "$WORK/scripts/build-spec.sh" <<'EOF'
#!/usr/bin/env bash
printf 'build-%s\n' "$*" >> "$CALLS"
if [[ "$1" == "${FAIL_BUILD:-}" ]]; then
    exit 1
fi
printf 'built RPM\n' > "$MQL_PROJECT_ROOT/RPMS/x86_64/$1-1.rpm"
EOF
    cat > "$WORK/scripts/run-in-chroot.sh" <<'EOF'
#!/usr/bin/env bash
printf 'legacy-chroot-backup\n' >> "$CALLS"
EOF
    printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/scripts/fetch-spec-sources.sh"
    printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/mountpoint"
    cat > "$WORK/bin/sudo" <<'EOF'
#!/usr/bin/env bash
set -eu
[[ "$1" == -n && "$2" == env ]]
shift 2
printf '%s\n' "$*" >> "$CALLS.sudo"
unset MQL_ROOTFS MQL_SNAPSHOT_DIR
exec env "$@"
EOF
    printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/createrepo_c"
    cat > "$WORK/scripts/acceptance-test.sh" <<'EOF'
#!/usr/bin/env bash
printf 'accept-%s\n' "$1" >> "$CALLS"
[[ "$1" != "${FAIL_ACCEPTANCE:-}" ]]
EOF
    chmod +x "$WORK/bin/"* "$WORK/scripts/"{acceptance-test,build-spec,fetch-spec-sources,run-in-chroot}.sh
    export PATH="$WORK/bin:$PATH"
}

ci_build() {
    cd "$WORK"
    bash -c '
        source "$MQL_PROJECT_ROOT/lib/ci.sh"
        ci_verify_runner() { :; }
        ci_clean_workspace() { :; }
        ci_setup_build_chroot() { :; }
        ci_check_disk_space() { :; }
        ci_setup_publisher_ssh() { echo publisher-access >> "$CALLS"; }
        mql_ci build-rpms --specs fixture,other
    '
}

@test "manual build refuses to run when the pre-build snapshot fails verification" {
    export CORRUPT_SNAPSHOT=pre-fixture
    run "$WORK/mql" build fixture
    [ "$status" -ne 0 ]
    [[ "$output" == *"sha256 mismatch"* ]]
    [ "$(< "$CALLS")" = pre-fixture ]
    [ ! -e "$WORK/RPMS/x86_64/fixture-1.rpm" ]
}

@test "unprivileged builds run only the snapshot gates through sudo with the selected paths" {
    [[ $EUID -ne 0 ]] || skip "requires an unprivileged test user"
    run "$WORK/mql" build fixture
    [ "$status" -eq 0 ]
    local runner="MQL_ROOTFS=$MQL_ROOTFS MQL_SNAPSHOT_DIR=$MQL_SNAPSHOT_DIR $WORK/mql backup snapshot create-upper"
    [ "$(<"$CALLS.sudo")" = "$runner pre-fixture"$'\n'"$runner post-fixture" ]
    [ "$(<"$CALLS")" = $'pre-fixture\nbuild-fixture\npost-fixture' ]
}

@test "manual build forwards flags and verifies both snapshots" {
    run "$WORK/mql" build fixture --both
    [ "$status" -eq 0 ]
    [ "$(< "$CALLS")" = $'pre-fixture\nbuild-fixture --both\npost-fixture' ]
}

@test "the build script validates the same explicit rootfs as the snapshot gate" {
    cp "$BATS_TEST_DIRNAME/../scripts/build-spec.sh" "$WORK/scripts/real-build-spec.sh"
    printf 'MQL_ROOTFS=%s/local-rootfs\n' "$WORK" > "$WORK/mql.local"
    printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/mountpoint"
    run "$WORK/scripts/real-build-spec.sh" fixture
    [ "$status" -eq 1 ]
    [[ "$output" == *"Overlay not mounted at $MQL_ROOTFS/merged"* ]]
}

@test "the build script passes the package spec and source directories to the chroot" {
    cp "$BATS_TEST_DIRNAME/../scripts/build-spec.sh" "$WORK/scripts/real-build-spec.sh"
    mkdir -p "$WORK/packages/fixture/sources" "$MQL_ROOTFS/merged/usr/bin"
    printf 'Name: fixture\nVersion: 1\nRelease: 1\nSource0: fixture.conf\n' > "$WORK/packages/fixture/fixture.spec"
    touch "$WORK/packages/fixture/sources/fixture.conf"
    printf '#!/usr/bin/env bash\nexit 99\n' > "$MQL_ROOTFS/merged/usr/bin/rpmbuild"
    printf '#!/usr/bin/env bash\necho "$@"\n' > "$WORK/bin/chroot"
    printf '#!/usr/bin/env bash\nexec "$@"\n' > "$WORK/bin/sudo"
    chmod +x "$MQL_ROOTFS/merged/usr/bin/rpmbuild" "$WORK/bin/chroot"
    cd "$WORK"
    run env BASH_ENV="$WORK/snapshot-test-env" scripts/real-build-spec.sh packages/fixture/fixture.spec
    [ "$status" -eq 0 ]
    [[ "$output" == *'-ba /workspace/packages/fixture/fixture.spec '* ]]
    [[ "$output" == *'_specdir /workspace/packages/fixture '* ]]
    [[ "$output" == *'_sourcedir /workspace/packages/fixture/sources '* ]]
}

@test "manual build takes a post snapshot after a failed build without masking the build failure" {
    export FAIL_BUILD=fixture
    run "$WORK/mql" build fixture
    [ "$status" -ne 0 ]
    [ "$(< "$CALLS")" = $'pre-fixture\nbuild-fixture\npost-fixture' ]
}

@test "CI stops without a build or publication when the pre snapshot fails verification" {
    export CORRUPT_SNAPSHOT=pre-fixture
    run ci_build
    [ "$status" -ne 0 ]
    [[ "$output" == *"sha256 mismatch"* ]]
    [ "$(< "$CALLS")" = pre-fixture ]
    [ ! -e "$WORK/RPMS/x86_64/fixture-1.rpm" ]
}

@test "CI fails when the post snapshot fails verification but retains built RPMs" {
    export CORRUPT_SNAPSHOT=post-fixture
    run ci_build
    [ "$status" -ne 0 ]
    [[ "$output" == *"sha256 mismatch"* ]]
    [ "$(< "$CALLS")" = $'pre-fixture\nbuild-fixture\npost-fixture' ]
    [ "$(< "$WORK/RPMS/x86_64/fixture-1.rpm")" = 'built RPM' ]
}

@test "CI takes verified snapshots around each build and tests each result without publisher access" {
    run ci_build
    [ "$status" -eq 0 ]
    [ "$(< "$CALLS")" = $'pre-fixture\nbuild-fixture\npost-fixture\npre-other\nbuild-other\npost-other\naccept-fixture\naccept-other' ]
}

@test "CI treats an ordinary build failure as a job failure" {
    export FAIL_BUILD=fixture
    run ci_build
    [ "$status" -eq 1 ]
    [[ "$output" == *"Build chain failed"* ]]
    ! grep -Eq '^(accept-|publisher-access)' "$CALLS"
}

@test "CI tests remaining packages but fails the job if acceptance fails" {
    export FAIL_ACCEPTANCE=fixture
    run ci_build
    [ "$status" -eq 1 ]
    grep -qx 'accept-fixture' "$CALLS"
    grep -qx 'accept-other' "$CALLS"
    ! grep -qx 'publisher-access' "$CALLS"
}

@test "CI refuses missing, invalid, or unsuccessful build state" {
    cd "$WORK"
    for state in '' '{invalid' '{"specs":[{"name":"fixture","status":"FAILED"}]}'; do
        if [[ -n "$state" ]]; then
            printf '%s\n' "$state" > .ci-build-state.json
        fi
        run bash -c 'source lib/ci.sh; ci_run_acceptance_tests'
        [ "$status" -eq 1 ]
        [ ! -s "$CALLS" ]
    done
}
