#!/usr/bin/env bats

setup() {
    local root="$BATS_TEST_DIRNAME/.."
    W="$BATS_TEST_TMPDIR"
    mkdir -p "$W"/{bin,lib,scripts,SPECS,RPMS/noarch}
    cp "$root/scripts/build-chain.sh" "$W/scripts/"
    cp "$root/lib/common.sh" "$W/lib/"
    touch "$W/SPECS/"{provider,consumer,other}.spec
    export MQL_PROJECT_ROOT="$W" CALLS="$W/calls" TEST_DEPS="$W/deps" DNF_ARGS="$W/dnf-args"
    export RPM_ARGS="$W/rpm-args" TMPDIR="$W" PATH="$W/bin:$PATH"
    : >"$CALLS"
    cat >"$W/mql" <<'EOF'
#!/usr/bin/env bash
set -eu
case "$1" in
    chroot)
        [[ $# -eq 3 && "$2" == --exec ]]
        /bin/sh -c "$3"
        ;;
    build)
        printf 'build %s\n' "$2" >>"$CALLS"
        if [[ "$2" == provider ]]; then touch "$MQL_PROJECT_ROOT/RPMS/noarch/provider-1-1.noarch.rpm"; fi
        ;;
    repo)
        [[ "$*" == 'repo update all' ]]
        printf 'repo update all\n' >>"$CALLS"
        exit "${TEST_REPO_STATUS:-0}"
        ;;
    *) exit 99 ;;
esac
EOF
    cat >"$W/bin/rpmbuild" <<'EOF'
#!/usr/bin/env bash
set -eu
[[ "$1" == -bd && "$2" == /mnt/workspace/SPECS/*.spec ]]
name=${2##*/}
printf 'check %s\n' "$name" >>"$CALLS"
if [[ "$name" != consumer.spec || ! -s "$TEST_DEPS" || -f "$TEST_DEPS.installed" ]]; then exit 0; fi
printf 'error: Failed build dependencies:\n' >&2
while IFS= read -r dep; do printf '\t%s is needed by consumer-1-1.x86_64\n' "$dep" >&2; done <"$TEST_DEPS"
exit 11
EOF
    cat >"$W/bin/dnf5" <<'EOF'
#!/usr/bin/env bash
set -eu
printf 'dnf\n' >>"$CALLS"
printf '%s\n' "$@" >"$DNF_ARGS"
[[ "${TEST_DNF_STATUS:-0}" == 0 ]] || { echo 'No matching provider'; exit "$TEST_DNF_STATUS"; }
destdir=
for arg; do
    case "$arg" in --setopt=destdir=*) destdir=${arg#--setopt=destdir=} ;; esac
done
if [[ -n "$destdir" ]]; then
    if [[ "${TEST_DNF_NOOP:-0}" == 0 ]]; then
        touch "$destdir/"{dev-provider-1-1.x86_64,transitive-1-1.noarch}.rpm
    fi
elif [[ "${TEST_DNF_NOOP:-0}" == 0 ]]; then
    touch "$TEST_DEPS.installed"
fi
EOF
    cat >"$W/bin/rpm" <<'EOF'
#!/usr/bin/env bash
set -eu
printf 'rpm\n' >>"$CALLS"
printf '%s\n' "$@" >"$RPM_ARGS"
[[ "${TEST_RPM_STATUS:-0}" == 0 ]] || { echo 'Digest verification failed'; exit "$TEST_RPM_STATUS"; }
touch "$TEST_DEPS.installed"
EOF
    printf '#!/usr/bin/env bash\nexit 0\n' >"$W/scripts/fetch-spec-sources.sh"
    chmod +x "$W/mql" "$W/scripts/fetch-spec-sources.sh" "$W/bin/"*
}

chain() { run "$W/scripts/build-chain.sh" "$@"; }

@test "satisfied requirements skip installation and preserve per-spec output" {
    chain consumer
    [ "$status" -eq 0 ]
    [[ "$output" == *'[OK] consumer'* ]]
    [ "$(<"$CALLS")" = $'check consumer.spec\nbuild consumer\nrepo update all' ]
    [ ! -e "$DNF_ARGS" ]
}

@test "refreshes noarch metadata before the next spec and keeps dependency expressions as whole arguments" {
    printf '%s\n' 'pkgconfig(thing) >= 2.1' '/usr/bin/generator' '(feature-a or (feature-b and feature-c >= 3))' >"$TEST_DEPS"
    chain provider,consumer
    [ "$status" -eq 0 ]
    [ "$(<"$CALLS")" = $'check provider.spec\nbuild provider\nrepo update all\ncheck consumer.spec\ndnf\ncheck consumer.spec\nbuild consumer\nrepo update all' ]
    grep -qxF -- '--refresh' "$DNF_ARGS"
    [ "$(grep '^--repo=' "$DNF_ARGS")" = $'--repo=maquilinux-local-x86_64\n--repo=maquilinux-local-noarch' ]
    cmp "$TEST_DEPS" <(sed '1,/^-y$/d' "$DNF_ARGS")
}

@test "unsigned development downloads local providers and installs them together with digest checks" {
    printf '%s\n' 'dev-provider >= 1' >"$TEST_DEPS"
    chain consumer --unsigned-dev
    [ "$status" -eq 0 ]
    local dir
    dir="$(sed -n 's/^--setopt=destdir=//p' "$DNF_ARGS")"
    [[ "$dir" == "$W"/mql-buildrequires.* ]]
    [ ! -e "$dir" ]
    [ "$(grep '^--repo=' "$DNF_ARGS")" = $'--repo=maquilinux-local-x86_64\n--repo=maquilinux-local-noarch' ]
    [ "$(sed '1,/^install$/d' "$DNF_ARGS")" = $'--downloadonly\n-y\ndev-provider >= 1' ]
    [ "$(<"$RPM_ARGS")" = $'--define\n_pkgverify_level digest\n--nosignature\n-Uvh\n'"$dir/dev-provider-1-1.x86_64.rpm"$'\n'"$dir/transitive-1-1.noarch.rpm" ]
    [ "$(<"$CALLS")" = $'check consumer.spec\ndnf\nrpm\ncheck consumer.spec\nbuild consumer\nrepo update all' ]
}

@test "an empty unsigned download is not an RPM transaction" {
    printf '%s\n' 'dev-provider >= 1' >"$TEST_DEPS"
    TEST_DNF_NOOP=1 chain consumer --unsigned-dev
    [ "$status" -ne 0 ]
    [[ "$output" == *'No RPMs downloaded for BuildRequires'* ]]
    [ "$(<"$CALLS")" = $'check consumer.spec\ndnf' ]
}

@test "a failed unsigned RPM transaction stops the chain" {
    printf '%s\n' 'dev-provider >= 1' >"$TEST_DEPS"
    TEST_RPM_STATUS=1 chain consumer,other --unsigned-dev --continue-on-failure
    [ "$status" -ne 0 ]
    [[ "$output" == *'Digest verification failed'* ]]
    [ "$(<"$CALLS")" = $'check consumer.spec\ndnf\nrpm' ]
    [ -z "$(find "$W" -maxdepth 1 -type d -name 'mql-buildrequires.*' -print -quit)" ]
}

@test "normal BuildRequires preserve signature checks and omit weak dependencies" {
    printf '%s\n' 'signed-provider >= 1' >"$TEST_DEPS"
    chain consumer
    [ "$status" -eq 0 ]
    [ "$(<"$DNF_ARGS")" = $'--refresh\n--disable-plugin=*\n--repo=maquilinux-local-x86_64\n--repo=maquilinux-local-noarch\n--setopt=install_weak_deps=False\ninstall\n-y\nsigned-provider >= 1' ]
    [ ! -e "$RPM_ARGS" ]
}

@test "option-like BuildRequires are refused before calling DNF" {
    printf '%s\n' '--repo=other' >"$TEST_DEPS"
    chain consumer
    [ "$status" -ne 0 ]
    [[ "$output" == *'Invalid BuildRequires: --repo=other'* ]]
    [ ! -e "$DNF_ARGS" ]
}

@test "a failed local DNF transaction blocks this build and the next spec" {
    printf '%s\n' 'missing >= 1' >"$TEST_DEPS"
    TEST_DNF_STATUS=1 chain consumer,other --continue-on-failure
    [ "$status" -ne 0 ]
    [[ "$output" == *'Unresolvable BuildRequires for consumer'*'missing >= 1'* ]]
    [[ "$output" == *'[FAIL] consumer'* ]]
    [ "$(<"$CALLS")" = $'check consumer.spec\ndnf' ]
    grep -qF 'No matching provider' "$W"/logs/consumer-*.log
}

@test "a successful transaction does not substitute for an RPM dependency check" {
    printf '%s\n' '(feature-a and feature-b >= 2)' >"$TEST_DEPS"
    TEST_DNF_NOOP=1 chain consumer,other
    [ "$status" -ne 0 ]
    [[ "$output" == *'Unresolvable BuildRequires for consumer'* ]]
    [ "$(<"$CALLS")" = $'check consumer.spec\ndnf\ncheck consumer.spec' ]
}

@test "metadata refresh failure prevents the next spec from seeing stale repodata" {
    TEST_REPO_STATUS=1 chain provider,consumer
    [ "$status" -ne 0 ]
    [[ "$output" == *'Failed to update repository metadata after building provider'* ]]
    [ "$(<"$CALLS")" = $'check provider.spec\nbuild provider\nrepo update all' ]
}

@test "dry-run runs no chroot commands, dependency transaction, build or metadata refresh" {
    printf '%s\n' 'missing >= 1' >"$TEST_DEPS"
    chain consumer,other --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *'[DRY-RUN]'*'BuildRequires'* ]]
    [ ! -s "$CALLS" ]
}
