#!/usr/bin/env bats
# scripts/vm-upgrade-drill.sh with PATH and project-root stubs; no VM, build or network.

setup() {
    W="$BATS_TEST_TMPDIR"
    export MQL_PROJECT_ROOT="$W/project" CALLS="$W/calls" PATH="$W/bin:$PATH"
    mkdir -p "$W/bin" "$MQL_PROJECT_ROOT"/{scripts,lib,RPMS/noarch,tests/fixtures/specs,tests/fixtures/answers/bios-ext4-plain}
    : >"$CALLS"
    cp "$BATS_TEST_DIRNAME/../scripts/vm-upgrade-drill.sh" "$MQL_PROJECT_ROOT/scripts/"
    cp "$BATS_TEST_DIRNAME/fixtures/specs/maqui-upgrade-probe.spec" "$MQL_PROJECT_ROOT/tests/fixtures/specs/"
    cp "$BATS_TEST_DIRNAME/../lib/arch.sh" "$MQL_PROJECT_ROOT/lib/"
    printf 'log_error() { echo "$*" >&2; }\n' >"$MQL_PROJECT_ROOT/lib/common.sh"
    printf 'FS=ext4\nENCRYPT=no\n' >"$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain/install.conf"
    echo 8 >"$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain/expect"
    echo iso >"$W/test.iso"
    ANSWERS="$MQL_PROJECT_ROOT/tests/fixtures/answers/bios-ext4-plain"

    cat >"$MQL_PROJECT_ROOT/mql" <<'EOF'
#!/usr/bin/env bash
echo "mql $*" >>"$CALLS"
[[ "$1" == build && "$2" == maqui-upgrade-probe && "$3" == --define ]] || exit 99
version="${4#probe_version }"
echo rpm >"$MQL_PROJECT_ROOT/RPMS/noarch/maqui-upgrade-probe-$version-1.m264.noarch.rpm"
EOF
    cat >"$MQL_PROJECT_ROOT/scripts/verify-repo-signatures.sh" <<'EOF'
#!/usr/bin/env bash
echo "verify $*" >>"$CALLS"
exit "${VERIFY_EXIT:-0}"
EOF
    cat >"$MQL_PROJECT_ROOT/scripts/vm-install.sh" <<'EOF'
#!/usr/bin/env bash
echo "vm-install $*" >>"$CALLS"
while (($#)); do [[ "$1" == --answers ]] && src="$2"; shift; done
rm -rf "$SEEN"
cp -R "$src" "$SEEN"
EOF
    printf '#!/usr/bin/env bash\necho "createrepo_c $*" >>"$CALLS"\n' >"$W/bin/createrepo_c"
    printf '#!/usr/bin/env bash\necho "$$" >"$W/http-pid"\nexec sleep 1000\n' >"$W/bin/python3"
    export SEEN="$W/answers-seen" W
    chmod +x "$MQL_PROJECT_ROOT/mql" "$MQL_PROJECT_ROOT/scripts/"*.sh "$W/bin/"*
}

teardown() {
    [[ ! -s "$W/http-pid" ]] || kill "$(<"$W/http-pid")" 2>/dev/null || true
}

drill() {
    run "$MQL_PROJECT_ROOT/scripts/vm-upgrade-drill.sh" run --iso "$W/test.iso" --firmware bios \
        --answers "$ANSWERS" --evidence "$W/evidence" "$@"
}

@test "dry-run prints the ordered plan and creates nothing" {
    drill --dry-run
    [ "$status" -eq 0 ]
    local order
    order=$(grep -n -e '^+ ' <<<"$output" | sed -E 's/^[0-9]+://')
    [[ "$order" == *"+ $MQL_PROJECT_ROOT/mql build maqui-upgrade-probe --define probe_version 1"*"probe_version 2"*"verify-repo-signatures.sh"*"createrepo_c --update"*"http.server"*"vm-install.sh run"* ]]
    [[ "$output" == *"--net user"*"--boots 1"*"--odd-task master-plan/R2.7"* ]]
    [ ! -s "$CALLS" ]
    [ ! -e "$MQL_PROJECT_ROOT/packages" ]
    [ ! -e "$W/evidence" ]
}

@test "a signed run builds both versions, indexes the snapshots and hands vm-install a gpgcheck probe" {
    export MQL_SIGN_FINGERPRINT=0123456789ABCDEF0123456789ABCDEF01234567
    drill
    [ "$status" -eq 0 ]
    local package="$MQL_PROJECT_ROOT/packages/maqui-upgrade-probe"
    [ -f "$package/maqui-upgrade-probe.spec" ]
    tar -tzf "$package/sources/maqui-upgrade-probe-2.tar.gz" | grep -qx 'maqui-upgrade-probe-2/probe.sh'
    [ ! -e "$MQL_PROJECT_ROOT/SPECS" ]
    [ ! -e "$MQL_PROJECT_ROOT/SOURCES" ]
    local snap="$MQL_PROJECT_ROOT/RPMS/upgrade-snapshots"
    [ -f "$snap/A/noarch/testing/maqui-upgrade-probe-1-1.m264.noarch.rpm" ]
    [ -f "$snap/B/noarch/testing/maqui-upgrade-probe-2-1.m264.noarch.rpm" ]
    [ ! -e "$snap/A/noarch/testing/maqui-upgrade-probe-2-1.m264.noarch.rpm" ]
    grep -qx "verify --expect $MQL_SIGN_FINGERPRINT $snap/A/noarch/testing" "$CALLS"
    grep -qx "createrepo_c --update $snap/B/noarch/testing" "$CALLS"
    grep -q 'vm-install .*--net user --boots 1 --odd-task master-plan/R2.7' "$CALLS"
    grep -q 'gpgcheck=1' "$SEEN/probe.sh"
    grep -q 'host=http://10.0.2.2:8080' "$SEEN/probe.sh"
    grep -q 'upgrade-snapshots/A/noarch/testing' "$SEEN/probe.sh"
    [ "$(cat "$SEEN/expect")" = 5 ]
    [ "$(cat "$SEEN/install.conf")" = $'FS=ext4\nENCRYPT=no' ]
    [ -s "$W/evidence/fixture-sha256.txt" ]
    ! kill -0 "$(<"$W/http-pid")" 2>/dev/null
}

@test "an unsigned fixture exits 3 with the signing command and nothing is installed" {
    VERIFY_EXIT=1 drill
    [ "$status" -eq 3 ]
    [[ "$output" == *"MQL_SIGN_REPO=$MQL_PROJECT_ROOT/RPMS/upgrade-snapshots/A scripts/batch-sign-rpms.sh --channel testing noarch"* ]]
    ! grep -q '^vm-install\|^createrepo_c' "$CALLS"
}

@test "signed fixtures are reused when the drill is run again" {
    drill
    [ "$status" -eq 0 ]
    : >"$CALLS"
    drill
    [ "$status" -eq 0 ]
    ! grep -q '^mql build' "$CALLS"
}

@test "--unsigned skips the signature check and relaxes only the guest gpgcheck" {
    drill --unsigned --odd-task master-plan/R2.7-dev
    [ "$status" -eq 0 ]
    ! grep -q '^verify' "$CALLS"
    grep -q 'gpgcheck=0' "$SEEN/probe.sh"
    grep -q -- '--odd-task master-plan/R2.7-dev' "$CALLS"
}

@test "usage errors exit 2" {
    run "$MQL_PROJECT_ROOT/scripts/vm-upgrade-drill.sh" run --firmware bios --answers "$ANSWERS"
    [ "$status" -eq 2 ]
    [[ "$output" == *"missing required --iso"* ]]
    drill --firmware invalid
    [ "$status" -eq 2 ]
    [[ "$output" == *"--firmware must be bios or uefi"* ]]
    run "$MQL_PROJECT_ROOT/scripts/vm-upgrade-drill.sh" run --iso "$W/test.iso" --answers "$W/none"
    [ "$status" -eq 2 ]
    [[ "$output" == *"answers dir needs install.conf"* ]]
}
