#!/usr/bin/env bash
set -euo pipefail

OUT_DIR="${1:-offline_requirements}"
mkdir -p "$OUT_DIR"

echo "[1/5] Collecting system info..."
CODENAME="$(. /etc/os-release && echo "${UBUNTU_CODENAME:-}")"
if [[ -z "${CODENAME}" && -x /usr/bin/lsb_release ]]; then
  CODENAME="$(lsb_release -sc)"
fi
KVER="$(uname -r)"

echo "$CODENAME" > "$OUT_DIR/ubuntu_codename.txt"
echo "$KVER"     > "$OUT_DIR/kernel_version.txt"

echo "[2/5] Detecting Broadcom driver package..."
DRIVER_PKG=""

if command -v ubuntu-drivers >/dev/null 2>&1; then
  # Try to parse recommended proprietary driver, typically bcmwl-kernel-source for 2015 MBP
  # Example lines: "driver : bcmwl-kernel-source - distro non-free recommended"
  DRIVER_PKG="$(ubuntu-drivers devices 2>/dev/null | awk '/recommended/ {print $3}' | head -n1 || true)"
fi

# Fallback guess (works on most Broadcom/2015 MBP: BCM4360)
if [[ -z "$DRIVER_PKG" ]]; then
  DRIVER_PKG="bcmwl-kernel-source"
fi

echo "$DRIVER_PKG" > "$OUT_DIR/driver_package.txt"
echo "Detected driver package: $DRIVER_PKG"

echo "[3/5] Decide supporting packages..."
# Headers for the running kernel + dkms (bcmwl is a DKMS module)
SUPPORT_PKGS=(
  "linux-headers-$(uname -r)"
  "dkms"
)

# You can add extras if you like:
# SUPPORT_PKGS+=("build-essential")

printf "%s\n" "${SUPPORT_PKGS[@]}" > "$OUT_DIR/support_packages.txt"

echo "[4/5] Create master package list..."
{
  echo "$DRIVER_PKG"
  printf "%s\n" "${SUPPORT_PKGS[@]}"
} | sort -u > "$OUT_DIR/packages.txt"

echo "[5/5] Summary"
echo "  Ubuntu codename : $(cat "$OUT_DIR/ubuntu_codename.txt")"
echo "  Kernel version  : $(cat "$OUT_DIR/kernel_version.txt")"
echo "  Driver package  : $(cat "$OUT_DIR/driver_package.txt")"
echo "  All packages    :"
cat "$OUT_DIR/packages.txt"

echo
echo "Next step: copy the whole '$OUT_DIR' folder to an online Ubuntu machine and run script 2."
