#!/usr/bin/env bats

setup() {
    SCRIPT="$BATS_TEST_DIRNAME/../scripts/seed-candidate.sh"
    W="$BATS_TEST_TMPDIR"
    export HOME="$W" GNUPGHOME="$W/signer" SEED_FIXTURE="$W/source"
    mkdir -p "$W/bin" "$W/dest" "$SEED_FIXTURE/repodata" "$SEED_FIXTURE/packages"
    cat >"$W/bin/curl" <<'EOF'
#!/usr/bin/env bash
set -eu
while (($#)); do
    case "$1" in
        -o|--output) out=$2; shift 2;;
        https://seed.invalid/*) src=$SEED_FIXTURE/${1#https://seed.invalid/}; shift;;
        *) shift;;
    esac
done
cp -- "$src" "$out"
EOF
    chmod +x "$W/bin/curl"
    source "$BATS_TEST_DIRNAME/fixtures/sign-key/rpm-fixture.bash"
}

teardown() {
    [[ ! -d "$GNUPGHOME" ]] || gpgconf --kill gpg-agent
}

metadata() {
    python3 - "$SEED_FIXTURE" "$@" <<'PY'
import gzip
import hashlib
import lzma
import os
import pathlib
import subprocess
import sys
from xml.sax.saxutils import quoteattr

root = pathlib.Path(sys.argv[1])
def sha(data):
    return hashlib.sha256(data).hexdigest()

packages = []
for href in sys.argv[2:]:
    path = root / href
    checksum = sha(path.read_bytes()) if path.is_file() else '0' * 64
    packages.append(f'<package type="rpm"><checksum type="sha256">{checksum}</checksum><location href={quoteattr(href)}/></package>')
primary = ('<metadata xmlns="http://linux.duke.edu/metadata/common">' + ''.join(packages) + '</metadata>').encode()
blob = gzip.compress(primary)
(root / 'repodata/primary.xml.gz').write_bytes(blob)
(root / 'repodata/repomd.xml').write_text(f'''<repomd xmlns="http://linux.duke.edu/metadata/repo"><data type="primary">
<checksum type="sha256">{sha(blob)}</checksum><open-checksum type="sha256">{sha(primary)}</open-checksum>
<location href="repodata/primary.xml.gz"/></data></repomd>''')
PY
}

seed() {
    run env PATH="$W/bin:$PATH" "$SCRIPT" --source https://seed.invalid --dest "$W/dest" \
        --keys "$W/key.asc" --report "$W/report.tsv"
}

@test "real rpmkeys admits trusted signed and digest-verified unsigned RPMs, preserving local RPMs" {
    for tool in rpmbuild rpmsign rpmkeys gpg; do command -v "$tool" >/dev/null || skip "$tool unavailable"; done
    fpr=$(make_fixture_signer "$GNUPGHOME")
    gpg --batch --armor --export "$fpr" >"$W/key.asc"
    fixture=$(build_fixture_rpm "$W/build")
    cp "$fixture" "$SEED_FIXTURE/packages/unsigned.rpm"
    cp "$fixture" "$SEED_FIXTURE/packages/signed.rpm"
    cp "$fixture" "$SEED_FIXTURE/packages/local.rpm"
    rpmsign --define "_gpg_name $fpr!" --define "_openpgp_sign_id $fpr!" \
        --define '_openpgp_sign gpg' --define '_gpg_sign_cmd_extra_args --batch' --resign "$SEED_FIXTURE/packages/signed.rpm"
    printf 'local only' >"$W/dest/local.rpm"
    metadata packages/signed.rpm packages/unsigned.rpm packages/local.rpm
    seed
    [ "$status" -eq 0 ]
    grep -Ex $'SIGNED-OK [[:xdigit:]]+\tsigned.rpm' "$W/report.tsv"
    grep -qx $'UNSIGNED\tunsigned.rpm' "$W/report.tsv"
    grep -qx $'KEPT-LOCAL\tlocal.rpm' "$W/report.tsv"
    cmp "$W/dest/signed.rpm" "$SEED_FIXTURE/packages/signed.rpm"
    cmp "$W/dest/unsigned.rpm" "$SEED_FIXTURE/packages/unsigned.rpm"
    [ "$(cat "$W/dest/local.rpm")" = 'local only' ]
}

@test "real rpmkeys rejects an unknown signer and tampered payload before admitting any RPM" {
    for tool in rpmbuild rpmsign rpmkeys gpg; do command -v "$tool" >/dev/null || skip "$tool unavailable"; done
    fpr=$(make_fixture_signer "$GNUPGHOME")
    trusted=$(make_fixture_signer "$W/trusted")
    GNUPGHOME="$W/trusted" gpg --batch --armor --export "$trusted" >"$W/key.asc"
    GNUPGHOME="$W/trusted" gpgconf --kill gpg-agent
    fixture=$(build_fixture_rpm "$W/build")
    cp "$fixture" "$SEED_FIXTURE/packages/unsigned.rpm"
    cp "$fixture" "$SEED_FIXTURE/packages/unknown.rpm"
    rpmsign --define "_gpg_name $fpr!" --define "_openpgp_sign_id $fpr!" \
        --define '_openpgp_sign gpg' --define '_gpg_sign_cmd_extra_args --batch' --resign "$SEED_FIXTURE/packages/unknown.rpm"
    cp "$SEED_FIXTURE/packages/unknown.rpm" "$SEED_FIXTURE/packages/tampered.rpm"
    python3 - "$SEED_FIXTURE/packages/tampered.rpm" <<'PY'
import sys
with open(sys.argv[1], 'r+b') as rpm:
    rpm.seek(-1, 2)
    last = rpm.read(1)
    rpm.seek(-1, 2)
    rpm.write(bytes([last[0] ^ 0xff]))
PY
    metadata packages/unsigned.rpm packages/unknown.rpm packages/tampered.rpm
    seed
    [ "$status" -eq 1 ]
    grep -qx $'UNSIGNED\tunsigned.rpm' "$W/report.tsv"
    grep -qx $'UNTRUSTED\tunknown.rpm' "$W/report.tsv"
    grep -qx $'CORRUPT\ttampered.rpm' "$W/report.tsv"
    [ -z "$(ls -A "$W/dest")" ]
}

@test "rejects traversal and duplicate package basenames before reading key files" {
    metadata packages/../escape.rpm
    seed
    [ "$status" -eq 1 ]
    [[ "$output" == *'unsafe package location'* ]]
    metadata a/same.rpm b/same.rpm
    seed
    [ "$status" -eq 1 ]
    [[ "$output" == *'duplicate package basename'* ]]
}

@test "checks the decompressed primary checksum for xz and zstd metadata" {
    local format
    for format in xz zstd; do command -v "$format" >/dev/null || skip "$format unavailable"; done
    for format in xz zst; do
        PRIMARY_COMPRESSION="$format" metadata packages/rpm.rpm
        sed -i -E 's#(<open-checksum type="sha256">)[[:xdigit:]]{64}#\10000000000000000000000000000000000000000000000000000000000000000#' "$SEED_FIXTURE/repodata/repomd.xml"
        seed
        [ "$status" -eq 1 ]
        [[ "$output" == *'expanded primary metadata checksum mismatch'* ]]
    done
}

@test "rejects altered repodata before reading key files" {
    metadata packages/rpm.rpm
    printf bad >>"$SEED_FIXTURE/repodata/primary.xml.gz"
    seed
    [ "$status" -eq 1 ]
    [[ "$output" == *'primary metadata checksum mismatch'* ]]
}

@test "strict mode fails on CORRUPT and admits nothing" {
    for tool in rpmbuild rpmsign rpmkeys gpg; do command -v "$tool" >/dev/null || skip "$tool unavailable"; done
    fpr=$(make_fixture_signer "$GNUPGHOME")
    gpg --batch --armor --export "$fpr" >"$W/key.asc"
    gpgconf --kill gpg-agent
    fixture=$(build_fixture_rpm "$W/build")
    cp "$fixture" "$SEED_FIXTURE/packages/signed.rpm"
    cp "$fixture" "$SEED_FIXTURE/packages/unsigned.rpm"
    cp "$fixture" "$SEED_FIXTURE/packages/corrupt.rpm"
    rpmsign --define "_gpg_name $fpr!" --define "_openpgp_sign_id $fpr!" \
        --define '_openpgp_sign gpg' --define '_gpg_sign_cmd_extra_args --batch' --resign "$SEED_FIXTURE/packages/signed.rpm"
    python3 - "$SEED_FIXTURE/packages/corrupt.rpm" <<'PY'
import sys
with open(sys.argv[1], 'r+b') as rpm:
    rpm.seek(-1, 2)
    last = rpm.read(1)
    rpm.seek(-1, 2)
    rpm.write(bytes([last[0] ^ 0xff]))
PY
    metadata packages/signed.rpm packages/unsigned.rpm packages/corrupt.rpm
    seed
    [ "$status" -eq 1 ]
    # Check the report was written with all three entries
    [ -f "$W/report.tsv" ]
    cat "$W/report.tsv"
    # Report format: RESULT[TAB]name where RESULT is SIGNED-OK <keyid>, UNSIGNED, CORRUPT, etc.
    grep -q 'SIGNED-OK' "$W/report.tsv"
    grep -q 'UNSIGNED' "$W/report.tsv"
    grep -q 'CORRUPT' "$W/report.tsv"
    [ -z "$(ls -A "$W/dest")" ]
}

@test "best-effort admits SIGNED-OK and UNSIGNED, writes quarantine report" {
    for tool in rpmbuild rpmsign rpmkeys gpg; do command -v "$tool" >/dev/null || skip "$tool unavailable"; done
    fpr=$(make_fixture_signer "$GNUPGHOME")
    gpg --batch --armor --export "$fpr" >"$W/key.asc"
    gpgconf --kill gpg-agent
    fixture=$(build_fixture_rpm "$W/build")
    cp "$fixture" "$SEED_FIXTURE/packages/signed.rpm"
    cp "$fixture" "$SEED_FIXTURE/packages/unsigned.rpm"
    cp "$fixture" "$SEED_FIXTURE/packages/corrupt.rpm"
    rpmsign --define "_gpg_name $fpr!" --define "_openpgp_sign_id $fpr!" \
        --define '_openpgp_sign gpg' --define '_gpg_sign_cmd_extra_args --batch' --resign "$SEED_FIXTURE/packages/signed.rpm"
    python3 - "$SEED_FIXTURE/packages/corrupt.rpm" <<'PY'
import sys
with open(sys.argv[1], 'r+b') as rpm:
    rpm.seek(-1, 2)
    last = rpm.read(1)
    rpm.seek(-1, 2)
    rpm.write(bytes([last[0] ^ 0xff]))
PY
    metadata packages/signed.rpm packages/unsigned.rpm packages/corrupt.rpm
    run env PATH="$W/bin:$PATH" "$SCRIPT" --source https://seed.invalid --dest "$W/dest" \
        --keys "$W/key.asc" --report "$W/report.tsv" --best-effort --quarantine-report "$W/quarantine.tsv"
    [ "$status" -eq 0 ]
    grep -q 'SIGNED-OK' "$W/report.tsv"
    grep -q 'UNSIGNED' "$W/report.tsv"
    grep -q 'CORRUPT' "$W/report.tsv"
    grep -q 'QUARANTINE' "$W/quarantine.tsv"
    cmp "$W/dest/signed.rpm" "$SEED_FIXTURE/packages/signed.rpm"
    cmp "$W/dest/unsigned.rpm" "$SEED_FIXTURE/packages/unsigned.rpm"
    [ ! -e "$W/dest/corrupt.rpm" ]

    mkdir "$W/untrusted-dest"
    trusted=$(make_fixture_signer "$W/unrelated")
    GNUPGHOME="$W/unrelated" gpg --batch --armor --export "$trusted" >"$W/unrelated.asc"
    GNUPGHOME="$W/unrelated" gpgconf --kill gpg-agent
    run env PATH="$W/bin:$PATH" "$SCRIPT" --source https://seed.invalid --dest "$W/untrusted-dest" \
        --keys "$W/unrelated.asc" --report "$W/untrusted.tsv" --best-effort --quarantine-report "$W/quarantine.tsv"
    [ "$status" -eq 1 ]
    grep -Fx $'UNTRUSTED\tsigned.rpm' "$W/untrusted.tsv"
    [ -z "$(ls -A "$W/untrusted-dest")" ]
}

@test "report-only emits report without moving any RPMs" {
    for tool in rpmbuild rpmsign rpmkeys gpg; do command -v "$tool" >/dev/null || skip "$tool unavailable"; done
    fpr=$(make_fixture_signer "$GNUPGHOME")
    gpg --batch --armor --export "$fpr" >"$W/key.asc"
    gpgconf --kill gpg-agent
    fixture=$(build_fixture_rpm "$W/build")
    cp "$fixture" "$SEED_FIXTURE/packages/signed.rpm"
    cp "$fixture" "$SEED_FIXTURE/packages/unsigned.rpm"
    rpmsign --define "_gpg_name $fpr!" --define "_openpgp_sign_id $fpr!" \
        --define '_openpgp_sign gpg' --define '_gpg_sign_cmd_extra_args --batch' --resign "$SEED_FIXTURE/packages/signed.rpm"
    metadata packages/signed.rpm packages/unsigned.rpm
    run env PATH="$W/bin:$PATH" "$SCRIPT" --source https://seed.invalid --dest "$W/dest" \
        --keys "$W/key.asc" --report "$W/report.tsv" --report-only
    [ "$status" -eq 0 ]
    grep -q 'SIGNED-OK' "$W/report.tsv"
    grep -q 'UNSIGNED' "$W/report.tsv"
    [ -z "$(ls -A "$W/dest")" ]
}

@test "best-effort without quarantine-report fails with usage error" {
    run env PATH="$W/bin:$PATH" "$SCRIPT" --source https://seed.invalid --dest "$W/dest" \
        --keys "$W/key.asc" --report "$W/report.tsv" --best-effort
    [ "$status" -eq 2 ]
    [[ "$output" == *'--best-effort requires --quarantine-report'* ]]
}

@test "report-only and best-effort are mutually exclusive" {
    run env PATH="$W/bin:$PATH" "$SCRIPT" --source https://seed.invalid --dest "$W/dest" \
        --keys "$W/key.asc" --report "$W/report.tsv" --report-only --best-effort --quarantine-report "$W/quarantine.tsv"
    [ "$status" -eq 2 ]
    [[ "$output" == *'not allowed with argument'* ]]
}