#!/usr/bin/env bash
set -euo pipefail
BUNDLE_TGZ="${1:-wifi-debs.tar.gz}"

[[ -f "$BUNDLE_TGZ" ]] || { echo "Usage: $0 <wifi-debs.tar.gz>"; exit 1; }

# Warn if Secure Boot is on (wl is unsigned)
if command -v mokutil >/dev/null 2>&1; then
  if mokutil --sb-state 2>/dev/null | grep -qi enabled; then
    echo "WARNING: Secure Boot is ENABLED. wl may fail to load."
    echo "  Disable validation (needs 2 reboots): sudo mokutil --disable-validation"
    echo
  fi
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
tar -C "$WORK" -xzf "$BUNDLE_TGZ"

echo "[install] creating temp local repo dir…"
cd "$WORK"

echo "[install] pre-blacklist conflicting modules…"
sudo install -m 0644 blacklist-broadcom.conf /etc/modprobe.d/blacklist-broadcom.conf || true

echo "[install] attempt strict offline install from local files only…"
set +e
sudo apt update || true   # will fail offline; harmless
# --no-download is the key: apt will FAIL rather than try the network
sudo apt install -y --no-download ./*.deb
RC=$?
set -e

if [[ $RC -ne 0 ]]; then
  echo
  echo "Install did not fully resolve with local files."
  echo "This means a .deb is missing from the bundle. Re-run step 2."
  exit 3
fi

echo "[install] (re)load wl module…"
sudo modprobe -r wl 2>/dev/null || true
sudo modprobe wl 2>/dev/null || true
nmcli radio wifi on 2>/dev/null || true

echo "All done. If Wi-Fi still doesn’t appear, reboot:  sudo reboot"
