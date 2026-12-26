#!/usr/bin/env bats

@test "Shadow's RPM manifest retains staged setuid bits without elevating account tools" {
    local spec="$BATS_TEST_DIRNAME/../packages/shadow/shadow.spec"
    local top="$BATS_TEST_TMPDIR"
    mkdir "$top/bin" "$top/build"
    cat >"$top/bin/make" <<'EOF'
#!/bin/sh
set -eu
for arg do
    case "$arg" in DESTDIR=*) FIXTURE_ROOT=${arg#DESTDIR=} ;; esac
done
mkdir -p "$FIXTURE_ROOT/usr/bin" "$FIXTURE_ROOT/usr/sbin"
for name in passwd su chfn chsh newgrp gpasswd chage expiry newuidmap newgidmap; do
    : >"$FIXTURE_ROOT/usr/bin/$name"
    chmod 4755 "$FIXTURE_ROOT/usr/bin/$name"
done
for name in useradd chpasswd vipw nologin; do
    : >"$FIXTURE_ROOT/usr/sbin/$name"
    chmod 0755 "$FIXTURE_ROOT/usr/sbin/$name"
done
ln -sf vipw "$FIXTURE_ROOT/usr/sbin/vigr"
EOF
    chmod +x "$top/bin/make"
    run rpmspec --parse --define "_builddir $top/build" "$spec"
    [ "$status" -eq 0 ]
    local manifest
    manifest="$(sed -n 's/^%files -f //p' <<<"$output")"
    [[ "$manifest" == "$top/build/"* ]]
    printf '%s\n' "$output" | sed -n '/^%install$/,/^%files/{ /^%/!p; }' >"$top/install"
    run env "PATH=$top/bin:$PATH" bash -e -o pipefail "$top/install"
    [ "$status" -eq 0 ]
    local name
    for name in passwd su chfn chsh newgrp gpasswd chage expiry newuidmap newgidmap; do
        [ "$(grep -F "/usr/bin/$name" "$manifest")" = "%attr(4755,root,root) /usr/bin/$name" ]
    done
    for name in useradd chpasswd vipw nologin vigr; do
        grep -Fx "/usr/sbin/$name" "$manifest"
    done
}
