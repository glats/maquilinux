#!/usr/bin/env bats
# scripts/batch-sign-rpms.sh: signing key chosen by full fingerprint and a
# side-effect-free --dry-run. gpg, rpmsign, rsync, rpm and rpmkeys are stubs
# (tests/fixtures/sign-key, tests/fixtures/repo-sig); the gpg listings were
# recorded from gpg 2.4 with throwaway fixture keys. No real key is used.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    SCRIPT="$ROOT/scripts/batch-sign-rpms.sh"
    SK="$ROOT/tests/fixtures/sign-key"
    RS="$ROOT/tests/fixtures/repo-sig"
    W="$BATS_TEST_TMPDIR"
    mkdir -p "$W/bin" "$W/cfg" "$W/repo/26.4/x86_64/stable" "$W/signed"
    ln -s "$SK/stub-gpg" "$W/bin/gpg"
    ln -s "$SK/stub-rpmsign" "$W/bin/rpmsign"
    ln -s "$SK/stub-rsync" "$W/bin/rsync"
    ln -s "$RS/stub-rpm" "$W/bin/rpm"
    ln -s "$RS/stub-rpm" "$W/bin/rpmkeys"
    export REPO_SIG_FIXTURES="$RS" STUB_SIGNED_DIR="$W/signed"
    export STUB_LOG="$W/rpm-calls" STUB_GPG_LOG="$W/gpg-calls" STUB_SIGN_LOG="$W/sign-calls" STUB_RSYNC_LOG="$W/rsync-calls"
    : >"$STUB_LOG"; : >"$STUB_GPG_LOG"; : >"$STUB_SIGN_LOG"; : >"$STUB_RSYNC_LOG"
    export STUB_GPG_COLONS="$SK/good.colons"
    SUBKEY=CEB0F95EC404AC47B0A9CF8FC5A7ED7CA0A2E623
    SUBKEY2=6DA91D490C4A0296BFEA57108118C29E3174F18D
    ENCKEY=9CEAC8F78D6FCFA15A9DC69523244348547DE537
    PRIMARY=6D8DC9072C5E006F9A139610D958D4B84310A092
    STAGING="$W/staging"
    REPO="$W/repo/26.4/x86_64/stable"
    unset GNUPGHOME MQL_SIGN_FINGERPRINT MQL_SIGN_GNUPGHOME MQL_SIGN_REPO MQL_SIGN_STAGING MQL_REPO_SYNC_HOST MQL_PUBLISHER_HOST MQL_REPO_SYNC_PATH MQL_RELEASEVER
}

add_rpm() {
    : >"$REPO/$1.rpm"
}

sign() {
    run env PATH="$W/bin:$PATH" MQL_PROJECT_ROOT="$W/cfg" \
        MQL_SIGN_FINGERPRINT="${FPR-$SUBKEY}" MQL_SIGN_REPO="$W/repo/26.4" MQL_SIGN_STAGING="$STAGING" \
        "$SCRIPT" "$@"
}

tree_state() {
    (cd "$W/repo" && find . | sort | xargs -d '\n' stat -c '%n %F %s %Y')
}

@test "signs by the full fingerprint of the subkey, forced with '!', never by user ID" {
    add_rpm signed-one
    add_rpm unsigned
    sign
    [ "$status" -eq 0 ]
    [ "$(cat "$STUB_SIGN_LOG")" = "--define _gpg_name $SUBKEY! --resign $STAGING/signed-one.rpm
--define _gpg_name $SUBKEY! --resign $STAGING/unsigned.rpm" ]
}

@test "the key is looked up by that fingerprint in the secret keyring before anything is pulled" {
    add_rpm unsigned
    sign
    [ "$status" -eq 0 ]
    [ "$(head -n 1 "$STUB_GPG_LOG")" = "GNUPGHOME= --batch --with-colons --fixed-list-mode --list-secret-keys $SUBKEY" ]
    [ "$(wc -l <"$STUB_GPG_LOG")" -eq 1 ]
}

@test "the second signing subkey of an overlapping rotation is selectable by its own fingerprint" {
    add_rpm unsigned
    FPR="$SUBKEY2" sign
    [ "$status" -eq 0 ]
    [ "$(cat "$STUB_SIGN_LOG")" = "--define _gpg_name $SUBKEY2! --resign $STAGING/unsigned.rpm" ]
}

@test "a lowercase fingerprint is accepted and normalised" {
    add_rpm unsigned
    FPR="${SUBKEY,,}" sign
    [ "$status" -eq 0 ]
    [[ "$(cat "$STUB_SIGN_LOG")" == *"_gpg_name $SUBKEY!"* ]]
}

@test "MQL_SIGN_GNUPGHOME selects the keyring for both the key check and rpmsign" {
    add_rpm unsigned
    run env PATH="$W/bin:$PATH" MQL_PROJECT_ROOT="$W/cfg" MQL_SIGN_FINGERPRINT="$SUBKEY" \
        MQL_SIGN_REPO="$W/repo/26.4" MQL_SIGN_STAGING="$STAGING" MQL_SIGN_GNUPGHOME="$W/keyring" \
        "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$(head -n 1 "$STUB_GPG_LOG")" == "GNUPGHOME=$W/keyring "* ]]
    [ "$(cat "$STUB_SIGN_LOG")" = "--define _gpg_name $SUBKEY! --define _gpg_path $W/keyring --resign $STAGING/unsigned.rpm" ]
}

@test "unattended signing passes noninteractive GnuPG options" {
    add_rpm unsigned
    run env PATH="$W/bin:$PATH" MQL_PROJECT_ROOT="$W/cfg" MQL_SIGN_FINGERPRINT="$SUBKEY" \
        MQL_SIGN_REPO="$W/repo/26.4" MQL_SIGN_STAGING="$STAGING" MQL_SIGN_GNUPGHOME="$W/keyring" \
        MQL_SIGN_UNATTENDED=1 "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$(cat "$STUB_SIGN_LOG")" == *"_gpg_sign_cmd_extra_args --batch --pinentry-mode loopback --passphrase ''"* ]]
}

@test "unattended signing cannot fall back to the publisher or the default keyring" {
    add_rpm unsigned
    run env PATH="$W/bin:$PATH" MQL_PROJECT_ROOT="$W/cfg" MQL_SIGN_FINGERPRINT="$SUBKEY" \
        MQL_SIGN_GNUPGHOME="$W/keyring" MQL_PUBLISHER_HOST=publisher.example.invalid \
        MQL_REPO_SYNC_PATH="$W/repo" MQL_RELEASEVER=26.4 MQL_SIGN_UNATTENDED=1 "$SCRIPT"
    [ "$status" -ne 0 ]
    [[ "$output" == *'unattended signing requires MQL_SIGN_REPO'* ]]
    [ ! -s "$STUB_RSYNC_LOG" ]
    MQL_SIGN_UNATTENDED=1 sign
    [ "$status" -ne 0 ]
    [[ "$output" == *'unattended signing requires MQL_SIGN_GNUPGHOME'* ]]
    [ ! -s "$STUB_GPG_LOG" ]
    [ ! -s "$STUB_RSYNC_LOG" ]
}

@test "the signer config is read from mql.local and the environment wins over it" {
    add_rpm unsigned
    printf 'MQL_SIGN_FINGERPRINT=%s\n' "$SUBKEY2" >"$W/cfg/mql.local"
    run env PATH="$W/bin:$PATH" MQL_PROJECT_ROOT="$W/cfg" MQL_SIGN_REPO="$W/repo/26.4" MQL_SIGN_STAGING="$STAGING" "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$(cat "$STUB_SIGN_LOG")" == *"_gpg_name $SUBKEY2!"* ]]
    : >"$STUB_SIGN_LOG"
    sign
    [ "$status" -eq 0 ]
    [[ "$(cat "$STUB_SIGN_LOG")" == *"_gpg_name $SUBKEY!"* ]]
}

@test "a short key ID, a 0x prefix, a user ID and an empty value are refused before any tool runs" {
    add_rpm unsigned
    local bad
    for bad in C5A7ED7CA0A2E623 A0A2E623 "0x$SUBKEY" "Maqui Linux Release <release@maquilinux.org>" "${SUBKEY:0:39}" "${SUBKEY}00" ""; do
        FPR="$bad" sign
        [ "$status" -ne 0 ]
        [[ "$output" == *"40-hex"* ]]
    done
    [ ! -s "$STUB_GPG_LOG" ]
    [ ! -s "$STUB_SIGN_LOG" ]
    [ ! -s "$STUB_RSYNC_LOG" ]
}

@test "refuses when the key is absent from the keyring" {
    add_rpm unsigned
    STUB_GPG_COLONS="" sign
    [ "$status" -ne 0 ]
    [[ "$output" == *"not in the secret keyring"* ]]
    [ ! -s "$STUB_SIGN_LOG" ]
    [ ! -s "$STUB_RSYNC_LOG" ]
}

@test "refuses a fingerprint the listing does not contain" {
    add_rpm unsigned
    FPR="0000000000000000000000000000000000000001" sign
    [ "$status" -ne 0 ]
    [[ "$output" == *"not in the secret keyring"* ]]
    [ ! -s "$STUB_SIGN_LOG" ]
}

@test "refuses an expired signing subkey" {
    add_rpm unsigned
    STUB_GPG_COLONS="$SK/expired.colons" FPR=247099DF1111DE7123E7DEFEA8DBAF4D97D342D5 sign
    [ "$status" -ne 0 ]
    [[ "$output" == *"expired"* ]]
    [ ! -s "$STUB_SIGN_LOG" ]
    [ ! -s "$STUB_RSYNC_LOG" ]
}

@test "refuses a primary key, even a signing-capable one, and the offline certify-only primary" {
    add_rpm unsigned
    STUB_GPG_COLONS="$SK/primary.colons" FPR=5463FF9A895D3D2666638056727A66E567B43875 sign
    [ "$status" -ne 0 ]
    [[ "$output" == *"not a subkey"* ]]
    FPR="$PRIMARY" sign
    [ "$status" -ne 0 ]
    [[ "$output" == *"not a subkey"* ]]
    [ ! -s "$STUB_SIGN_LOG" ]
}

@test "refuses a subkey that is not signing-capable" {
    add_rpm unsigned
    FPR="$ENCKEY" sign
    [ "$status" -ne 0 ]
    [[ "$output" == *"cannot sign"* ]]
    [ ! -s "$STUB_SIGN_LOG" ]
    [ ! -s "$STUB_RSYNC_LOG" ]
}

@test "refuses when gpg is not available" {
    add_rpm unsigned
    mkdir -p "$W/nogpg"
    for tool in rpmsign rsync rpm rpmkeys; do ln -s "$W/bin/$tool" "$W/nogpg/$tool"; done
    for tool in bash env awk sed grep find sort cat mkdir rmdir ls dirname basename head tr date wc cut tty mktemp readlink; do
        ln -s "$(command -v "$tool")" "$W/nogpg/$tool"
    done
    run env PATH="$W/nogpg" MQL_PROJECT_ROOT="$W/cfg" MQL_SIGN_FINGERPRINT="$SUBKEY" \
        MQL_SIGN_REPO="$W/repo/26.4" MQL_SIGN_STAGING="$STAGING" "$W/nogpg/bash" "$SCRIPT"
    [ "$status" -ne 0 ]
    [[ "$output" == *"gpg not found"* ]]
    [ ! -s "$STUB_SIGN_LOG" ]
}

@test "an RPM already signed by the target key is not signed again" {
    add_rpm signed-one
    add_rpm already
    printf '%s\n' "${SUBKEY: -16}" >"$W/signed/already"
    sign
    [ "$status" -eq 0 ]
    [ "$(cat "$STUB_SIGN_LOG")" = "--define _gpg_name $SUBKEY! --resign $STAGING/signed-one.rpm" ]
}

@test "after signing the staged RPMs are verified against the fingerprint and pushed back" {
    add_rpm signed-one
    add_rpm unsigned
    sign
    [ "$status" -eq 0 ]
    [[ "$output" == *"# result: OK"* ]]
    mapfile -t calls <"$STUB_RSYNC_LOG"
    [ "${#calls[@]}" -eq 2 ]
    [ "${calls[0]}" = "-a --include=*.rpm --exclude=* $W/repo/26.4/x86_64/stable/ $STAGING/" ]
    [ "${calls[1]}" = "-a --checksum --include=*.rpm --exclude=* $STAGING/ $W/repo/26.4/x86_64/stable/" ]
    [ ! -e "$STAGING/signed-one.rpm" ]
}

@test "a failing rpmsign aborts the run without pushing and keeps the staged RPMs" {
    add_rpm unsigned
    STUB_SIGN_FAIL=1 sign
    [ "$status" -ne 0 ]
    [ "$(wc -l <"$STUB_RSYNC_LOG")" -eq 1 ]
    [ -e "$STAGING/unsigned.rpm" ]
    [[ "$output" != *"# result: OK"* ]]
}

@test "when verification after signing fails nothing is pushed and the staged RPMs are kept" {
    add_rpm unsigned
    STUB_SIGN_NOOP=1 sign
    [ "$status" -ne 0 ]
    [ "$(wc -l <"$STUB_RSYNC_LOG")" -eq 1 ]
    [ -e "$STAGING/unsigned.rpm" ]
}

@test "a corrupt RPM stops the run before anything is signed" {
    add_rpm unsigned
    add_rpm corrupt-truncated
    sign
    [ "$status" -ne 0 ]
    [[ "$output" == *"corrupt"* ]]
    [ ! -s "$STUB_SIGN_LOG" ]
    [ "$(wc -l <"$STUB_RSYNC_LOG")" -eq 1 ]
}

@test "a non-empty staging directory is refused and left alone" {
    add_rpm unsigned
    mkdir -p "$STAGING"
    : >"$STAGING/leftover.rpm"
    sign
    [ "$status" -ne 0 ]
    [ -e "$STAGING/leftover.rpm" ]
    [ ! -s "$STUB_SIGN_LOG" ]
}

@test "--channel and the architecture select the directory under the release tree" {
    mkdir -p "$W/repo/26.4/i686/testing"
    : >"$W/repo/26.4/i686/testing/unsigned.rpm"
    sign --channel testing i686
    [ "$status" -eq 0 ]
    [[ "$(head -n 1 "$STUB_RSYNC_LOG")" == *"$W/repo/26.4/i686/testing/ $STAGING/" ]]
}

@test "the script names no machine, no fixed staging path and no signer user ID" {
    run grep -nE 'rog\.local|/tmp/sign-batch|security@maqui-linux\.org|_gpg_name \$\{?GPG_NAME|/srv/glats' "$SCRIPT"
    [ "$status" -ne 0 ]
}

@test "dry-run lists each RPM it would sign with its current signer, the target and the count" {
    add_rpm signed-one
    add_rpm unsigned
    add_rpm already
    printf '%s\n' "${SUBKEY: -16}" >"$W/signed/already"
    sign --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"target fingerprint: $SUBKEY"* ]]
    [[ "$output" == *$'would sign\t2E9258E3C9C5DA0C\t'"$REPO/signed-one.rpm"* ]]
    [[ "$output" == *$'would sign\tUNSIGNED\t'"$REPO/unsigned.rpm"* ]]
    [[ "$output" != *$'would sign\t'*"already.rpm"* ]]
    [[ "$output" == *"RPMs to sign: 2 of 3"* ]]
}

@test "dry-run never calls gpg, rpmsign or rsync and leaves the tree and staging untouched" {
    add_rpm signed-one
    add_rpm unsigned
    local before after
    before="$(tree_state)"
    sign --dry-run
    [ "$status" -eq 0 ]
    after="$(tree_state)"
    [ "$before" = "$after" ]
    [ ! -s "$STUB_GPG_LOG" ]
    [ ! -s "$STUB_SIGN_LOG" ]
    [ ! -s "$STUB_RSYNC_LOG" ]
    [ ! -e "$STAGING" ]
    [ -z "$(ls -A "$W/signed")" ]
    run grep -vE '^(rpm -qp --nosignature --qf |rpmkeys -Kv )' "$STUB_LOG"
    [ -z "$output" ]
}

@test "dry-run against a remote source pulls into staging read-only, lists, and removes the pull" {
    add_rpm signed-one
    run env PATH="$W/bin:$PATH" MQL_PROJECT_ROOT="$W/cfg" MQL_SIGN_FINGERPRINT="$SUBKEY" \
        MQL_SIGN_REPO="publisher.example.invalid:$W/repo/26.4" MQL_SIGN_STAGING="$STAGING" "$SCRIPT" --dry-run
    [ "$status" -eq 0 ]
    [ "$(cat "$STUB_RSYNC_LOG")" = "-a --include=*.rpm --exclude=* publisher.example.invalid:$W/repo/26.4/x86_64/stable/ $STAGING/" ]
    [[ "$output" == *$'would sign\t2E9258E3C9C5DA0C\t'"$STAGING/signed-one.rpm"* ]]
    [ ! -s "$STUB_GPG_LOG" ]
    [ ! -s "$STUB_SIGN_LOG" ]
    [ ! -e "$STAGING/signed-one.rpm" ]
    [ -e "$REPO/signed-one.rpm" ]
}

@test "dry-run reports corrupt RPMs and fails" {
    add_rpm corrupt-payload
    sign --dry-run
    [ "$status" -ne 0 ]
    [[ "$output" == *"corrupt"* ]]
}

@test "dry-run needs a valid fingerprint format but no key in the keyring" {
    add_rpm unsigned
    STUB_GPG_COLONS="" sign --dry-run
    [ "$status" -eq 0 ]
    FPR=C5A7ED7CA0A2E623 sign --dry-run
    [ "$status" -ne 0 ]
}

@test "the source defaults to the publisher host, config path, release and channel" {
    run env PATH="$W/bin:$PATH" MQL_PROJECT_ROOT="$W/cfg" MQL_SIGN_FINGERPRINT="$SUBKEY" MQL_SIGN_STAGING="$STAGING" \
        MQL_PUBLISHER_HOST=publisher.example.invalid MQL_REPO_SYNC_PATH=/srv/example MQL_RELEASEVER=26.4 \
        "$SCRIPT" --dry-run
    [[ "$(cat "$STUB_RSYNC_LOG")" == *" publisher.example.invalid:/srv/example/26.4/x86_64/stable/ $STAGING/" ]]
}

@test "without MQL_SIGN_REPO and without a publisher host the script refuses and never calls rsync" {
    run env PATH="$W/bin:$PATH" MQL_PROJECT_ROOT="$W/cfg" MQL_SIGN_FINGERPRINT="$SUBKEY" MQL_SIGN_STAGING="$STAGING" \
        "$SCRIPT"
    [ "$status" -ne 0 ]
    [[ "$output" == *"MQL_PUBLISHER_HOST"* ]]
    [ ! -s "$STUB_RSYNC_LOG" ]
    [ ! -s "$STUB_SIGN_LOG" ]
}

@test "an unknown option or channel is a usage error" {
    sign --bogus
    [ "$status" -eq 2 ]
    sign --channel nightly
    [ "$status" -eq 2 ]
}
