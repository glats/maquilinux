#!/usr/bin/env bash
# build-spec.sh - Build Maquilinux RPMs inside chroot
#
# Usage:
#   ./build-spec.sh <spec-name> [options]
#
# Options:
#   --arch=x86_64|i686|noarch - Target architecture
#   --both                    - Build both x86_64 and i686
#   --skip-tests, --nocheck - Skip test/check phase (faster builds)
#   --nodeps              - Skip BuildRequires resolution (bootstrap mode)
#
# This script ALWAYS runs rpmbuild inside the Maqui Linux chroot,
# following the LFS pattern. It works on any host distro (NixOS, Ubuntu, Arch).
#
# Prerequisites:
#   - Overlay mounted at $MQL_ROOTFS/merged
#   - Workspace bind-mounted at $MQL_ROOTFS/merged/workspace
#   - Virtual filesystems mounted (proc, dev, etc.)
#
# Examples:
#   ./build-spec.sh bash
#   ./build-spec.sh glibc --both
#   ./build-spec.sh python3 --arch x86_64
#   ./build-spec.sh nettle --skip-tests    # Skip %check section for faster build

set -euo pipefail

SCRIPT_DIR_EARLY="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR_EARLY/../lib/common.sh"

# ============================================================================
# Argument parsing
# ============================================================================

if [ "$#" -lt 1 ]; then
  echo "Usage: $0 <spec-name> [--arch=x86_64|i686|noarch] [--both]" >&2
  exit 1
fi

SPEC_INPUT="$1"
shift

TARGET_CPU=""
BUILD_BOTH="false"
SKIP_TESTS="false"
SKIP_DEPS="false"
EXTRA_ARGS=()

while (( "$#" )); do
  case "$1" in
    --arch=*)
      TARGET_CPU="${1#--arch=}"
      ;;
    --arch)
      shift
      TARGET_CPU="${1:-}"
      ;;
    --both)
      BUILD_BOTH="true"
      ;;
        --skip-tests|--nocheck)
            SKIP_TESTS="true"
            ;;
        --nodeps)
            SKIP_DEPS="true"
            ;;
    --)
      shift
      EXTRA_ARGS+=("$@")
      break
      ;;
    *)
      EXTRA_ARGS+=("$1")
      ;;
  esac
  shift || true
done

# Add --nocheck to EXTRA_ARGS if skip-tests is enabled
if [[ "$SKIP_TESTS" == "true" ]]; then
EXTRA_ARGS+=("--nocheck")
fi

# Add --nodeps to EXTRA_ARGS if bootstrap mode is enabled
if [[ "$SKIP_DEPS" == "true" ]]; then
EXTRA_ARGS+=("--nodeps")
fi

# ============================================================================
# Configuration
# ============================================================================

# Workspace root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOPDIR="$(dirname "$SCRIPT_DIR")"

# Load config files (order: mql.conf then mql.local)
pre_rootfs="${MQL_ROOTFS:-}"
if [[ -f "$TOPDIR/mql.conf" ]]; then
  source "$TOPDIR/mql.conf" 2>/dev/null || true
fi
if [[ -f "$TOPDIR/mql.local" ]]; then
  source "$TOPDIR/mql.local" 2>/dev/null || true
fi

# Resolve rootfs path via lib/common.sh helper
MQL_ROOTFS="${pre_rootfs:-$(get_rootfs_path)}"

# Chroot target (overlay merged directory)
CHROOT_TARGET="$MQL_ROOTFS/merged"

# Ensure RPM tree exists on host (for output)
mkdir -p "$TOPDIR"/{BUILD,BUILDROOT,RPMS/{noarch,x86_64,i686},SOURCES,SRPMS}

# ============================================================================
# Find sudo (NixOS-compatible, via lib/common.sh)
# ============================================================================

SUDO_CMD="$(find_sudo)"

# ============================================================================
# Verify chroot environment
# ============================================================================

verify_chroot() {
  # Check overlay mounted
  if ! mountpoint -q "$CHROOT_TARGET" 2>/dev/null; then
    echo "ERROR: Overlay not mounted at $CHROOT_TARGET" >&2
    echo "Run: sudo mount -t overlay overlay -o lowerdir=$MQL_ROOTFS/base,upperdir=$MQL_ROOTFS/layers/upper,workdir=$MQL_ROOTFS/layers/work $CHROOT_TARGET" >&2
    exit 1
  fi

  # Check workspace bind-mounted (mql chroot --mount binds mnt/workspace)
  if ! mountpoint -q "$CHROOT_TARGET/workspace" 2>/dev/null &&
     ! mountpoint -q "$CHROOT_TARGET/mnt/workspace" 2>/dev/null; then
    echo "ERROR: Workspace not bind-mounted at $CHROOT_TARGET/workspace" >&2
    echo "Run: sudo mount --bind $TOPDIR $CHROOT_TARGET/workspace" >&2
    exit 1
  fi

  # Check rpmbuild exists in chroot
  if [[ ! -x "$CHROOT_TARGET/usr/bin/rpmbuild" ]]; then
    echo "ERROR: rpmbuild not found in chroot at $CHROOT_TARGET/usr/bin/rpmbuild" >&2
    echo "The rootfs must have rpm package installed." >&2
    exit 1
  fi
}

# ============================================================================
# Resolve spec file
# ============================================================================

if [[ "$SPEC_INPUT" == *.spec ]]; then
  SPEC_NAME="$SPEC_INPUT"
else
  SPEC_NAME="${SPEC_INPUT}.spec"
fi
SPEC_SOURCE="${SPEC_NAME##*/}"
SPEC_SOURCE="${SPEC_SOURCE%.spec}"
SPEC_FILE="$(mql_resolve_spec "$SPEC_INPUT" "$TOPDIR")" || SPEC_FILE=""
if [[ -z "$SPEC_FILE" || ! -f "$SPEC_FILE" || "$SPEC_FILE" != "$TOPDIR/"* ]]; then
  echo "ERROR: Spec not found: $SPEC_INPUT" >&2
  exit 1
fi
SPEC_REL="${SPEC_FILE#"$TOPDIR"/}"
SPEC_NAME="${SPEC_FILE##*/}"

# Detect noarch
SPEC_IS_NOARCH=0
if grep -Eq '^[[:space:]]*BuildArch:[[:space:]]*noarch([[:space:]]|$)' "$SPEC_FILE"; then
  SPEC_IS_NOARCH=1
  TARGET_CPU="noarch"
  BUILD_BOTH="false"
fi

# ============================================================================
# Check sources exist
# ============================================================================

check_sources() {
  local spec="$1"
  local sources_dir="$TOPDIR/SOURCES"
  local package_sources_dir="$TOPDIR/packages/$SPEC_SOURCE/sources"
  local source_path=""
  
  # Extract Source0 from spec and expand macros
  local source_file name version release
  source_file=$(grep -E '^Source0:' "$spec" | awk '{print $2}' | head -1 || true)
  name=$(grep '^Name:' "$spec" | awk '{print $2}' | head -1)
  version=$(grep '^Version:' "$spec" | awk '{print $2}' | head -1)
  release=$(grep '^Release:' "$spec" | awk '{print $2}' | sed 's/%{.*$//' | head -1)
  
  if [[ -n "$source_file" ]]; then
    # Expand common macros
    source_file=$(echo "$source_file" | sed "s/%{name}/$name/g")
    source_file=$(echo "$source_file" | sed "s/%{version}/$version/g")
    source_file=$(echo "$source_file" | sed "s/%{release}/$release/g")
    source_file=$(echo "$source_file" | sed 's/%{[?]*_isa}//g')
    source_file=$(echo "$source_file" | sed 's/%{[?]*dist}//g')
    
    # If it's a URL, extract just the filename (basename)
    if echo "$source_file" | grep -Eq '^https?://|^ftp://'; then
      source_file=$(basename "$source_file" | sed 's/?.*$//')
    fi
    
    if [[ -f "$package_sources_dir/$source_file" ]]; then
      source_path="$package_sources_dir/$source_file"
    elif [[ -f "$sources_dir/$source_file" ]]; then
      source_path="$sources_dir/$source_file"
    else
      echo "ERROR: Source not found: $sources_dir/$source_file" >&2
      echo "Download it first: ./scripts/fetch-spec-sources.sh ${SPEC_SOURCE}" >&2
      return 1
    fi
    echo "[build] Found source: $source_file"
  fi
}

# ============================================================================
# Run rpmbuild inside chroot
# ============================================================================

run_rpmbuild_in_chroot() {
  local target="$1"
  shift || true
  
  local target_args=()
  if [[ -n "$target" ]]; then
    target_args=("--target" "$target")
  fi
  
  echo "[build] Building $SPEC_NAME for ${target:-host} inside chroot..."
  
  # Build the rpmbuild command to run inside chroot
  # The workspace is mounted at /workspace inside chroot
  local rpmbuild_cmd=(
    /usr/bin/rpmbuild -ba "/workspace/$SPEC_REL"
    --define "_topdir /workspace"
    --define "_builddir /workspace/BUILD"
    --define "_buildrootdir /workspace/BUILDROOT"
    --define "_specdir /workspace/SPECS"
    --define "_sourcedir /workspace/SOURCES"
    --define "_rpmdir /workspace/RPMS"
    --define "_srcrpmdir /workspace/SRPMS"
    "${target_args[@]}"
    "${EXTRA_ARGS[@]}"
  )
  
  # Execute inside chroot using LFS pattern
  # -i clears environment, we set only what's needed
  local chroot_cmd=(
    /usr/bin/env -i
    HOME=/root
    TERM="${TERM:-xterm}"
    PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
    "${rpmbuild_cmd[@]}"
  )
  
  # Run chroot (requires root)
  # Note: no exec here -- must return for --both multi-arch support
  if [[ $EUID -eq 0 ]]; then
    chroot "$CHROOT_TARGET" "${chroot_cmd[@]}"
  else
    if [[ -z "$SUDO_CMD" ]]; then
      echo "ERROR: sudo not found (required for chroot)" >&2
      exit 1
    fi
    "$SUDO_CMD" chroot "$CHROOT_TARGET" "${chroot_cmd[@]}"
  fi
}

# ============================================================================
# Detect i686 support in spec
# ============================================================================

supports_i686() {
  if grep -Eq '^ExclusiveArch:[[:space:]]*x86_64' "$SPEC_FILE"; then
    return 1
  fi
  grep -Eq 'i686-pc-linux-gnu|/usr/lib/i386-linux-gnu|_target_cpu.*i686|%ifarch[[:space:]]+i686|gcc[[:space:]]+-m32' "$SPEC_FILE"
}

# ============================================================================
# Main
# ============================================================================

verify_chroot
check_sources "$SPEC_FILE" || exit 1

if [[ "$BUILD_BOTH" = "true" ]]; then
  run_rpmbuild_in_chroot x86_64
  # After x86_64 succeeds, build i686 variant if spec supports it
  if supports_i686; then
    echo "[build] Building i686 variant..."
    run_rpmbuild_in_chroot i686
    echo "[build] Both x86_64 and i686 built successfully."
  else
    echo "[build] Spec does not support i686 (no conditionals found) -- skipping 32-bit build"
  fi
elif [[ -n "$TARGET_CPU" ]]; then
  run_rpmbuild_in_chroot "$TARGET_CPU"
else
  run_rpmbuild_in_chroot ""
fi
