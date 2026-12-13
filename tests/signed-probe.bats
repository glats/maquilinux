#!/usr/bin/env bats

setup() {
    W="$BATS_TEST_TMPDIR"
    PROBE="$BATS_TEST_DIRNAME/fixtures/probes/signed-r1.sh"
    mkdir -p "$W/bin" "$W/media"
    cp "$PROBE" "$W/media/probe.sh"
    for f in unsigned altered untrusted trusted; do echo "$f" >"$W/media/$f.rpm"; done
    echo some-public-package >"$W/media/public-package"
    export STATE="$W/state" CALLS="$W/calls"
    : >"$CALLS"
    cat >"$W/bin/dnf5" <<'EOF'
#!/bin/sh
echo "dnf5 $*" >>"$CALLS"
for last; do :; done
case "$last" in
    */trusted.rpm) [ "${MODE:-}" = refuse-all ] && { echo 'GPG check FAILED'; exit 1; }; touch "$STATE"; exit 0 ;;
    */*.rpm) [ "${MODE:-}" = accept-all ] && { touch "$STATE"; exit 0; }
             [ "${MODE:-}" = vague ] && { echo 'Error: no'; exit 1; }
             echo 'Public key for fixture is not installed; GPG check FAILED'; exit 1 ;;
    *) touch "$STATE.pub"; exit 0 ;;
esac
EOF
    cat >"$W/bin/rpm" <<'EOF'
#!/bin/sh
[ "$2" = some-public-package ] && { [ -n "$PRESENT" ] || [ -e "$STATE.pub" ]; exit; }
[ -e "$STATE" ]
EOF
    chmod +x "$W/bin/dnf5" "$W/bin/rpm"
}

probe() {
    run env PATH="$W/bin:$PATH" "$@" sh "$W/media/probe.sh"
}

@test "refuses the three bad fixtures, installs the trusted one and a public package, all with gpg checking on" {
    probe MODE=ok
    [ "$status" -eq 0 ]
    [ "$output" = "$(printf 'MAQUI_PROBE_%s_EXIT:0\n' 1 2 3 4 5)" ]
    [ "$(grep -c -- "--disable-repo=\* --setopt=localpkg_gpgcheck=1 install -y" "$CALLS")" -eq 4 ]
    grep -qx 'dnf5 install -y some-public-package' "$CALLS"
}

@test "a package manager that accepts an unsigned fixture fails the refusal probes" {
    probe MODE=accept-all
    [[ "$output" == *"MAQUI_PROBE_1_EXIT:1"* ]]
    [[ "$output" == *"MAQUI_PROBE_3_EXIT:1"* ]]
}

@test "a refusal that does not name the signature or digest is not accepted" {
    probe MODE=vague
    [[ "$output" == *"MAQUI_PROBE_1_EXIT:1"* ]]
}

@test "a public package that is already installed proves nothing and fails its probe" {
    probe MODE=ok PRESENT=1
    [[ "$output" == *"MAQUI_PROBE_5_EXIT:1"* ]]
}

@test "a trusted fixture that cannot be installed fails its probe" {
    probe MODE=refuse-all
    [[ "$output" == *"MAQUI_PROBE_4_EXIT:1"* ]]
}
