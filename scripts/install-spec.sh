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
      echo "ERROR: Unknown install option: $1" >&2
      exit 1
      ;;
  esac
  shift || true
done

case "$TARGET_ARCH" in
  ""|x86_64|i686|noarch) ;;
  *) echo "ERROR: Unsupported architecture: $TARGET_ARCH" >&2; exit 1 ;;
esac

# Workspace root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOPDIR="$(dirname "$SCRIPT_DIR")"

# Find RPMs for package
find_rpms() {
  local pkg="$1"
  local arch="$2"
  local rpms_dir="$TOPDIR/RPMS"
  
  local repo_arch f newest
  for repo_arch in "$arch" noarch; do
    newest=""
    for f in "$rpms_dir/$repo_arch/$pkg"-*."$repo_arch".rpm; do
      [[ -f "$f" && ! -L "$f" ]] || continue
      if [[ -z "$newest" || "$f" -nt "$newest" ]]; then
        newest="$f"
      fi
    done
    if [[ -n "$newest" ]]; then
      printf '%s\n' "$newest"
      return 0
    fi
  done
  return 1
}

install_rpm() {
  local rpm_file="$1" repo_path quoted command tool
  repo_path="/mnt/repo/${rpm_file#"$TOPDIR/RPMS/"}"
  quoted="'${repo_path//\'/\'\\\'\'}'"
  if [[ "$INSTALL_NODEPS" == true ]]; then
    tool=rpm
    command="rpm -Uvh --nodeps $quoted"
  else
    tool=dnf5
    command="dnf5 install -y $quoted"
  fi

  echo "[install] Installing ${rpm_file##*/}..."
  if mql_chroot_exec "$command"; then
    echo "[install]   $tool installed ${rpm_file##*/}"
    return 0
  fi
  echo "[install] ERROR: $tool install failed for $rpm_file (path in chroot: $repo_path)" >&2
  return 1
}

# Detect i686 support
supports_i686() {
  local spec
  spec="$(mql_spec_file "$PKG_NAME" "$TOPDIR")" || return 1
  [ -f "$spec" ] || return 1
  grep -Eq '^ExclusiveArch:[[:space:]]*x86_64' "$spec" && return 1
  grep -Eq 'i686-pc-linux-gnu|/usr/lib/i386-linux-gnu|_target_cpu.*i686|gcc[[:space:]]+-m32' "$spec"
}

# Collect RPMs to install
TO_INSTALL=()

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
