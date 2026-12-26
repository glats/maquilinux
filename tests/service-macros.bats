#!/usr/bin/env bats
# Tests for the maquilinux-macros service scriptlet macros (OpenRC backend).
# Text-only checks, so they run without rpm on any host.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    MACRO="$ROOT/packages/maquilinux-macros/sources/macros.maquilinux-service"
    SPEC="$ROOT/packages/maquilinux-macros/maquilinux-macros.spec"
    export MQL_RELEASEVER=26.4
}

# macro_body <enable|disable|restart>
# Prints the named macro's definition: from its `%maqui_service_<name>()` line
# through the terminating `%{nil}` line.
macro_body() {
    awk -v name="$1" '
        index($0, "%maqui_service_" name "()") == 1 { found=1 }
        found { print }
        found && index($0, "%{nil}") != 0 { exit }
    ' "$MACRO"
}

@test "macro file defines exactly the three service macros" {
    [ -f "$MACRO" ]
    run grep -cE '^%maqui_service_(enable|disable|restart)\(\)' "$MACRO"
    [ "$status" -eq 0 ]
    [ "$output" -eq 3 ]
}

@test "enable is gated on first install, disable on erase, restart on upgrade" {
    macro_body enable | grep -qF '[ "$1" -eq 1 ]'
    macro_body disable | grep -qF '[ "$1" -eq 0 ]'
    macro_body restart | grep -qF '[ "$1" -ge 1 ]'
}

@test "every rc-update/rc-service invocation is command -v guarded" {
    local m body
    for m in enable disable restart; do
        body="$(macro_body "$m")"
        if echo "$body" | grep -qE '(^|[;[:space:]])rc-update (add|del)'; then
            echo "$body" | grep -qF 'command -v rc-update' \
                || { echo "$m: rc-update used without command -v guard"; return 1; }
        fi
        if echo "$body" | grep -qE '(^|[;[:space:]])rc-service (stop|status|restart)'; then
            echo "$body" | grep -qF 'command -v rc-service' \
                || { echo "$m: rc-service used without command -v guard"; return 1; }
        fi
    done
}

@test "every rc-update/rc-service invocation ends with || : (never fails transaction)" {
    local bad
    bad=$(grep -E '(^|[;[:space:]])rc-(update|service) ' "$MACRO" \
        | grep -vF 'command -v' \
        | grep -vE '^[[:space:]]*#' \
        | grep -vE '\|\|[[:space:]]*(:|true)' || true)
    [ -z "$bad" ] || { echo "unterminated invocation lines:"; echo "$bad"; return 1; }
}

@test "enable and disable default to runlevel default" {
    macro_body enable | grep -qF 'default'
    macro_body disable | grep -qF 'default'
}

@test "spec installs Source0 into rpmconfigdir macros.d" {
    [ -f "$SPEC" ]
    local inst
    inst=$(sed -n '/^%install/,/^%files/p' "$SPEC")
    echo "$inst" | grep -qF '%{SOURCE0}'
    echo "$inst" | grep -qF '%{_rpmconfigdir}/macros.d/macros.maquilinux-service'
}

@test "spec lists the macro file in %files" {
    sed -n '/^%files/,/^%changelog/p' "$SPEC" \
        | grep -qF '%{_rpmconfigdir}/macros.d/macros.maquilinux-service'
}

@test "spec passes mql lint spec with no violations" {
    run "$ROOT/mql" lint spec "$SPEC"
    [ "$status" -eq 0 ]
    [[ "$output" == *"0 violation(s)"* ]]
}

@test "rpm --eval expands the three macros (skipped when rpm missing)" {
    if ! command -v rpm >/dev/null 2>&1; then
        skip "rpm not installed"
    fi
    run rpm --macros "$MACRO" --eval '%maqui_service_enable foo'
    [ "$status" -eq 0 ]
    [[ "$output" == *"rc-update add foo default"* ]]
    run rpm --macros "$MACRO" --eval '%maqui_service_disable foo'
    [[ "$output" == *"rc-update del foo default"* ]]
    run rpm --macros "$MACRO" --eval '%maqui_service_restart foo'
    [[ "$output" == *"rc-service foo restart"* ]]
}
