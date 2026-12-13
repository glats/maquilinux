#!/usr/bin/env bats

setup() {
    command -v gpg >/dev/null || skip 'gpg unavailable'
    SCRIPT="$BATS_TEST_DIRNAME/../scripts/release-key-ceremony.sh"
    export HOME="$BATS_TEST_TMPDIR"
    export MAQUI_AUTOSIGN_GNUPGHOME="$HOME/autosign" MAQUI_PUBLIC_OUT="$HOME/public.asc"
    export GNUPGHOME="$HOME/fixture" MAQUI_GPG_EXTRA='--batch --pinentry-mode loopback --passphrase='
    mkdir -m 700 "$GNUPGHOME" "$HOME/offline"
}

teardown() {
    GNUPGHOME="$HOME/fixture" gpgconf --kill gpg-agent
    if [[ -d "$MAQUI_AUTOSIGN_GNUPGHOME" ]]; then
        GNUPGHOME="$MAQUI_AUTOSIGN_GNUPGHOME" gpgconf --kill gpg-agent
    fi
}

@test "certifies a new subkey but installs only that secret and can sign after the agent stops" {
    gpg --batch --pinentry-mode loopback --passphrase '' --quick-generate-key 'Ceremony Fixture <ceremony@invalid>' rsa2048 cert never
    primary=$(gpg --batch --with-colons --list-keys | awk -F: '$1=="fpr" {print $10; exit}')
    gpg --batch --pinentry-mode loopback --passphrase '' --quick-add-key "$primary" rsa2048 sign 1y
    gpg --batch --pinentry-mode loopback --passphrase '' --armor --export-secret-keys "$primary" >"$HOME/offline/maqui-primary-and-subkeys.asc"
    mkdir "$HOME/bin"
    printf '#!/usr/bin/env bash\nexit 1\n' >"$HOME/bin/ln"
    chmod +x "$HOME/bin/ln"
    run env PATH="$HOME/bin:$PATH" bash -c 'source "$1"; cmd_add_autosign_subkey "$2" "$3"' _ "$SCRIPT" "$HOME/offline" "$primary"
    [ "$status" -eq 0 ]
    fpr=$(sed -n 's/^automation signing fingerprint: //p' <<<"$output")
    [[ "$fpr" =~ ^[0-9A-F]{40}$ ]]
    listing=$(GNUPGHOME="$MAQUI_AUTOSIGN_GNUPGHOME" gpg --batch --with-colons --list-secret-keys)
    [[ $(awk -F: '$1=="sec" {print $15}' <<<"$listing") == '#' ]]
    [[ $(awk -F: '$1=="ssb" && $15=="+" {print $3, $12}' <<<"$listing") == '4096 s' ]]
    gpg --batch --show-keys --with-colons "$MAQUI_PUBLIC_OUT" | grep -q "$fpr"
    backup="$HOME/offline/maqui-primary-and-subkeys-$(date -u +%Y%m%d).asc"
    [[ $(stat -c %a "$backup") == 600 ]]
    GNUPGHOME="$MAQUI_AUTOSIGN_GNUPGHOME" gpgconf --kill gpg-agent
    printf probe | GNUPGHOME="$MAQUI_AUTOSIGN_GNUPGHOME" gpg --batch --pinentry-mode loopback --passphrase '' -u "$fpr!" --detach-sign >"$HOME/probe.sig"
    run bash -c 'source "$1"; cmd_add_autosign_subkey "$2" "$3"' _ "$SCRIPT" "$HOME/offline" "$primary"
    [ "$status" -ne 0 ]
    [[ "$output" == *'already holds a secret key'* ]]
}

@test "a missing backup does not create a keyring or a public file" {
    run "$SCRIPT" add-autosign-subkey "$HOME/offline"
    [ "$status" -ne 0 ]
    [[ "$output" == *'offline backup is missing'* ]]
    [ ! -e "$MAQUI_AUTOSIGN_GNUPGHOME" ]
    [ ! -e "$MAQUI_PUBLIC_OUT" ]
}
