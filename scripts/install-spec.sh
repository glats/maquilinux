#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR_EARLY="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR_EARLY/../lib/common.sh"
# shellcheck source=../lib/chroot.sh
source "$SCRIPT_DIR_EARLY/../lib/chroot.sh"

# Install Maquilinux RPMs to the rootfs
# Usage:
#   ./install-spec.sh <package-name> [--arch=x86_64|i686] [--both]
#
# Examples:
#   ./install-spec.sh bash
#   ./install-spec.sh glibc --both
#   ./install-spec.sh linux --arch x86_64

if [ "$#" -lt 1 ]; then
  echo "Usage: $0 <package-name> [--arch=x86_64|i686] [--both] [--nodeps]" >&2
  exit 1
fi

PKG_NAME="$1"
shift

TARGET_ARCH=""
INSTALL_BOTH="false"
INSTALL_NODEPS="false"

while (( "$#" )); do
  case "$1" in
    --arch=*)
      TARGET_ARCH="${1#--arch=}"
      ;;
    --arch)
      shift
      TARGET_ARCH="${1:-}"
      ;;
    --both)
      INSTALL_BOTH="true"
      ;;
    --nodeps)
      INSTALL_NODEPS="true"
      ;;
    *)
      ;;
  esac
  shift || true
done

# Workspace root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOPDIR="$(dirname "$SCRIPT_DIR")"

# Rootfs paths (overlay chroot)
MQL_ROOTFS="$(get_rootfs_path)"
ROOTFS="${MQL_ROOTFS}/merged"

# rpm is only used inside the chroot via mql_chroot_exec; no host-side rpm needed
if ! mql_chroot_exec "command -v dnf5 >/dev/null" > /dev/null 2>&1; then
  echo "ERROR: dnf5 not available in chroot" >&2
  exit 1
fi

# Find RPMs for package
find_rpms() {
  local pkg="$1"
  local arch="$2"
  local rpms_dir="$TOPDIR/RPMS"
  
  local found=()
  
  # Check arch-specific
  if [ -d "$rpms_dir/$arch" ]; then
    for f in "$rpms_dir/$arch/$pkg"-*."$arch".rpm; do
      [ -f "$f" ] && found+=("$f")
    done
  fi
  
  # Check noarch
  if [ -d "$rpms_dir/noarch" ]; then
    for f in "$rpms_dir/noarch/$pkg"-*.noarch.rpm; do
      [ -f "$f" ] && found+=("$f")
    done
  fi
  
  if [ ${#found[@]} -eq 0 ]; then
    return 1
  fi
  
  # Return newest if multiple
  if [ ${#found[@]} -gt 1 ]; then
    stat -c '%Y %n' "${found[@]}" | sort -rn | head -1 | cut -d' ' -f2-
  else
    echo "${found[0]}"
  fi
}

# rpm is now only used inside chroot via mql_chroot_exec; host-side rpm variables removed

# Install RPM via dnf5 inside chroot only
install_rpm() {
  local rpm_file="$1"
  local repo_path

  echo "[install] Installing $(basename "$rpm_file")..."

  # Convert host RPMS path to chroot /mnt/repo path
  # rpm_file is like /host/path/RPMS/x86_64/pkg-1.rpm or /host/path/RPMS/noarch/pkg-1.rpm
  case "$rpm_file" in
    */RPMS/x86_64/*)
      repo_path="/mnt/repo/x86_64/$(basename "$rpm_file")"
      ;;
    */RPMS/i686/*)
      repo_path="/mnt/repo/i686/$(basename "$rpm_file")"
      ;;
    */RPMS/noarch/*)
      repo_path="/mnt/repo/noarch/$(basename "$rpm_file")"
      ;;
    *)
      echo "[install] ERROR: RPM not under RPMS/archdir: $rpm_file" >&2
      return 1
      ;;
  esac

  # Use dnf5 inside chroot with the chroot-visible path
  local dnf5_opts="install -y --nogpgcheck"
  if [[ "${MQL_INSTALL_UNSIGNED:-0}" == 1 || "${MQL_COMPOSE_UNSIGNED:-0}" == 1 ]]; then
    dnf5_opts="$dnf5_opts --setopt=maquilinux-local-x86_64.gpgcheck=0 --setopt=maquilinux-local-noarch.gpgcheck=0"
  fi
  if mql_chroot_exec "dnf5 $dnf5_opts '$repo_path'" > /dev/null 2>&1; then
    echo "[install]   dnf5 installed $(basename "$rpm_file")"
    return 0
  fi

  # No fallback to host rpm; dnf5 failure is an error
  echo "[install] ERROR: dnf5 install failed for $rpm_file (path in chroot: $repo_path)" >&2
  return 1
}

# Detect i686 support
supports_i686() {
  local spec="$TOPDIR/SPECS/${PKG_NAME}.spec"
  [ -f "$spec" ] || return 1
  grep -Eq '^ExclusiveArch:[[:space:]]*x86_64' "$spec" && return 1
  grep -Eq 'i686-pc-linux-gnu|/usr/lib/i386-linux-gnu|_target_cpu.*i686|gcc[[:space:]]+-m32' "$spec"
}

# Collect RPMs to install
declare -a TO_INSTALL

if [ "$INSTALL_BOTH" = "true" ] && supports_i686; then
  for arch in x86_64 i686; do
    rpm=$(find_rpms "$PKG_NAME" "$arch") && TO_INSTALL+=("$rpm")
  done
elif [ -n "$TARGET_ARCH" ]; then
  rpm=$(find_rpms "$PKG_NAME" "$TARGET_ARCH") && TO_INSTALL+=("$rpm")
else
  rpm=$(find_rpms "$PKG_NAME" "x86_64") && TO_INSTALL+=("$rpm")
  
  # Auto-install -devel for x86_64
  devel_rpm=$(find_rpms "${PKG_NAME}-devel" "x86_64" 2>/dev/null || true)
  [ -n "$devel_rpm" ] && TO_INSTALL+=("$devel_rpm")
fi

if [ ${#TO_INSTALL[@]} -eq 0 ]; then
  echo "ERROR: No RPMs found for '$PKG_NAME'" >&2
  echo "Run build-spec.sh first?" >&2
  exit 1
fi

# Install
for rpm in "${TO_INSTALL[@]}"; do
  install_rpm "$rpm" || exit 1
done

echo "[install] Done."
# Only reached when executed directly
