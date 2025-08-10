#!/usr/bin/env bash
set -euo pipefail

BUNDLE_TGZ="${1:-wifi-debs.tar.gz}"
REQ_DIR="${2:-offline_requirements}"

if [[ ! -f "$BUNDLE_TGZ" ]]; then
  echo "Usage: $0 <wifi-debs.tar.gz> [offline_requirements_dir]"
  exit 1
fi
if [[ ! -f "$REQ_DIR/packages.txt" ]]; then
  echo "ERROR: '$REQ_DIR/packages.txt' not found. Provide the same offline_requirements dir from step 1."
  exit 1
fi

WORK_DIR="$(mktemp -d)"
cleanup() { rm -rf "$WORK_DIR"; }
trap cleanup EXIT

echo "[1/5] Unpacking bundle..."
tar -C "$WORK_DIR" -xzf "$BUNDLE_TGZ"

echo "[2/5] Installing from local .debs (no internet needed)..."
DEB_DIR="$WORK_DIR"
DEB_COUNT="$(find "$DEB_DIR" -maxdepth 1 -type f -name '*.deb' | wc -l | tr -d ' ')"
if [[ "$DEB_COUNT" -eq 0 ]]; then
  echo "ERROR: No .deb files in bundle."
  exit 1
fi

# Prefer apt to resolve local dependencies among the provided .debs
sudo apt-get update || true   # will fail offline, that's fine
sudo apt install -y ./"$DEB_DIR"/*.deb || {
  echo "First pass failed; trying dpkg then fix."
  sudo dpkg -i ./"$DEB_DIR"/*.deb || true
  sudo apt -f install -y || true
}

echo "[3/5] Ensure kernel headers present for current kernel..."
KVER="$(uname -r)"
if ! dpkg -s "linux-headers-$KVER" >/dev/null 2>&1; then
  echo "WARNING: linux-headers-$KVER not installed. If your bundle included headers for a different kernel,"
  echo "you may need to reboot into that kernel or re-run step 2 for this exact kernel version."
fi

echo "[4/5] Install/activate the driver package..."
DRIVER_PKG="$(cat "$REQ_DIR/driver_package.txt")"
echo "Installing driver package: $DRIVER_PKG"
sudo apt install -y "$DRIVER_PKG" || true

echo "[5/5] Load/reload Wi-Fi module..."
# Broadcom wl module (bcmwl) is common for 2015 MBP
if lsmod | grep -q '^wl'; then
  sudo modprobe -r wl || true
fi
sudo modprobe wl || true

echo
echo "All done. If Wi-Fi doesn’t show up immediately, reboot:"
echo "  sudo reboot"
