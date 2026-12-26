#!/usr/bin/env bats
# Tests that Maqui-owned specs publish a URL on a domain the project controls.
# The project owns maquilinux.org and its subdomains (odd/tasks/distro-quality-stack.md
# L11/L12); a spec URL on any other domain is a broken reference.
# Text-only, so it runs offline on any host.

setup() {
    ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    PACKAGES="$ROOT/packages"
}

# spec_url_host <spec>: print the host of the spec's URL header.
spec_url_host() {
    sed -nE 's|^URL:[[:space:]]*[A-Za-z]+://([^/]+).*|\1|p' "$1" | head -1
}

@test "the base spec publishes the canonical project URL" {
    host=$(spec_url_host "$PACKAGES/maquilinux/maquilinux.spec")
    [ -n "$host" ] || { echo "maquilinux.spec: no URL header"; return 1; }
    [ "$host" = "maquilinux.org" ] || {
        echo "maquilinux.spec: URL host '$host' is not maquilinux.org"
        return 1
    }
}

@test "no spec publishes a project-named domain the project does not own" {
    for spec in "$PACKAGES"/*/*.spec; do
        host=$(spec_url_host "$spec")
        # Only project-named hosts are in scope; upstream packages keep their
        # own URLs.
        case "$host" in
            *maquilinux*|*maqui-linux*) ;;
            *) continue ;;
        esac
        case "$host" in
            maquilinux.org|*.maquilinux.org) ;;
            *) echo "$(basename "$spec"): URL host '$host' is not a project domain"; return 1 ;;
        esac
    done
}
