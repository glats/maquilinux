#!/usr/bin/env bats

setup() {
    PROJECT="$BATS_TEST_TMPDIR/project"
    export CALLS="$BATS_TEST_TMPDIR/calls" HOST_RPM="$BATS_TEST_TMPDIR/host-rpm"
    GUEST="$BATS_TEST_TMPDIR/guest"
    HOST="$BATS_TEST_TMPDIR/host"
    export GUEST
    mkdir -p "$PROJECT"/{scripts,lib,RPMS/{x86_64,i686,noarch}} "$GUEST" "$HOST"
    cp "$BATS_TEST_DIRNAME/../scripts/install-spec.sh" "$PROJECT/scripts/"
    SCRIPT="$PROJECT/scripts/install-spec.sh"
    printf 'get_rootfs_path() { printf "%%s\\n" "$BATS_TEST_TMPDIR/rootfs"; }\n' > "$PROJECT/lib/common.sh"
    cat > "$PROJECT/lib/chroot.sh" <<'EOF'
mql_chroot_exec() {
    printf 'enter\n' >> "$CALLS"
    PATH="$GUEST:$PATH" /bin/sh -c "$1"
}
EOF
    cat > "$GUEST/dnf5" <<'EOF'
#!/bin/sh
printf 'dnf5\n' >> "$CALLS"
printf '<%s>\n' "$@" >> "$CALLS"
if [ "${DNF5_FAIL:-0}" = 1 ]; then
    printf 'fixture: dependency resolution failed\n' >&2
    exit 1
fi
EOF
    cat > "$GUEST/rpm" <<'EOF'
#!/bin/sh
printf 'guest rpm\n' >> "$CALLS"
printf '<%s>\n' "$@" >> "$CALLS"
EOF
    cat > "$HOST/rpm" <<'EOF'
#!/bin/sh
: > "$HOST_RPM"
exit 99
EOF
    chmod +x "$SCRIPT" "$GUEST/"* "$HOST/rpm"
    export PATH="$HOST:$PATH"
    : > "$CALLS"
}

teardown() {
    [ ! -e "$HOST_RPM" ]
}

@test "requested architecture wins even when a noarch package is newer" {
    touch -t 202601010000 "$PROJECT/RPMS/i686/test-1-1.i686.rpm"
    touch "$PROJECT/RPMS/noarch/test-1-1.noarch.rpm" "$PROJECT/RPMS/x86_64/test-1-1.x86_64.rpm"
    run "$SCRIPT" test --arch i686
    [ "$status" -eq 0 ]
    [ "$(< "$CALLS")" = $'enter\ndnf5\n<install>\n<-y>\n</mnt/repo/i686/test-1-1.i686.rpm>' ]
}

@test "noarch is used when the requested architecture is absent" {
    touch "$PROJECT/RPMS/noarch/test-1-1.noarch.rpm"
    run "$SCRIPT" test --arch x86_64
    [ "$status" -eq 0 ]
    grep -Fx '</mnt/repo/noarch/test-1-1.noarch.rpm>' "$CALLS"
}

@test "missing RPM does not enter chroot" {
    run "$SCRIPT" missing-pkg
    [ "$status" -ne 0 ]
    [[ "$output" == *'No RPMs found'* ]]
    [ ! -s "$CALLS" ]
}

@test "DNF failure preserves stderr and does not fall back to any RPM command" {
    touch "$PROJECT/RPMS/x86_64/test-1-1.x86_64.rpm"
    DNF5_FAIL=1 run "$SCRIPT" test --arch x86_64
    [ "$status" -ne 0 ]
    [[ "$output" == *'fixture: dependency resolution failed'*'ERROR: dnf5 install failed'* ]]
    [ "$(< "$CALLS")" = $'enter\ndnf5\n<install>\n<-y>\n</mnt/repo/x86_64/test-1-1.x86_64.rpm>' ]
}

@test "a quote and shell syntax in an RPM filename remain one literal argument" {
    local name="test-1'; touch INJECTED; #-1.x86_64.rpm"
    touch "$PROJECT/RPMS/x86_64/$name"
    cd "$BATS_TEST_TMPDIR"
    run "$SCRIPT" test --arch x86_64
    [ "$status" -eq 0 ]
    [ ! -e INJECTED ]
    grep -Fx "</mnt/repo/x86_64/$name>" "$CALLS"
}

@test "explicit nodeps runs RPM inside the chroot without a DNF fallback" {
    touch "$PROJECT/RPMS/x86_64/test-1-1.x86_64.rpm"
    run "$SCRIPT" test --nodeps --arch x86_64
    [ "$status" -eq 0 ]
    [ "$(< "$CALLS")" = $'enter\nguest rpm\n<-Uvh>\n<--nodeps>\n</mnt/repo/x86_64/test-1-1.x86_64.rpm>' ]
}
