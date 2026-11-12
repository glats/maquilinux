#!/bin/bash
# scripts/provision-rootfs.sh — Run inside chroot after RPM install
# Verifies all Capa 1 requirements are met
set -e

echo "=== Capa 1 Verification ==="

PASS=0
FAIL=0

# Rootfs the checks run against (defaults to /, the chroot root). Overridable
# so the script can be tested against a fake rootfs tree.
TARGET="${PROVISION_ROOTFS:-/}"
# Project root for images/services/<init>.list and lib/image-services.sh.
PROJECT_ROOT="${MQL_PROJECT_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"

source "$PROJECT_ROOT/lib/image-services.sh"

check() {
    local desc="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        echo "  PASS: $desc"
        PASS=$((PASS + 1))
    else
        echo "  FAIL: $desc"
        FAIL=$((FAIL + 1))
    fi
}

# 1. DNS
echo "[1/6] Checking /etc/resolv.conf..."
check "resolv.conf exists" test -f "$TARGET/etc/resolv.conf"
check "resolv.conf has nameservers" grep -q nameserver "$TARGET/etc/resolv.conf"

# 2. CA certs
echo "[2/6] Checking CA certificates..."
check "ca-certificates.crt exists" test -f "$TARGET/etc/ssl/certs/ca-certificates.crt"
check "ca-bundle.crt symlink" test -L "$TARGET/etc/pki/tls/certs/ca-bundle.crt"
check "cert.pem exists" test -f "$TARGET/etc/ssl/cert.pem"

# 3. Repo file
echo "[3/6] Checking repo configuration..."
check "maquilinux.repo exists" test -f "$TARGET/etc/yum.repos.d/maquilinux.repo"
check "gpgcheck=1 in repo" grep -q 'gpgcheck=1' "$TARGET/etc/yum.repos.d/maquilinux.repo"
check "gpgkey in repo" grep -q 'gpgkey=' "$TARGET/etc/yum.repos.d/maquilinux.repo"

# 4. GPG key
echo "[4/6] Checking GPG key..."
check "GPG key file exists" test -f "$TARGET/etc/pki/rpm-gpg/RPM-GPG-KEY-maquilinux"
check "GPG key in RPM DB" sh -c 'rpm -qa gpg-pubkey* | grep -q gpg-pubkey'

# 5. Boot services (declared in images/services/<init>.list)
echo "[5/6] Checking boot services..."
while read -r runlevel service; do
    check "boot service ${service} in ${runlevel} runlevel" \
        image_services_verify_openrc "$TARGET" "$runlevel" "$service"
done < <(image_services_entries "${MQL_INIT:-openrc}")

# 6. curl/SSL config
echo "[6/6] Checking SSL/curl configuration..."
check "curlrc exists" test -f "$TARGET/etc/curlrc"
check "SSL cert profile script" test -f "$TARGET/etc/profile.d/ssl-cert.sh"

echo ""
echo "=== Results: $PASS passed, $FAIL failed ==="
if [ "$FAIL" -gt 0 ]; then
    echo "SOME CHECKS FAILED"
    exit 1
fi
echo "All checks passed"
