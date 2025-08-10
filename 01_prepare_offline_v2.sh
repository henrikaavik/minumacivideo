#!/usr/bin/env bash
set -euo pipefail

OUT_DIR="${1:-offline_requirements}"
mkdir -p "$OUT_DIR"

echo "[prep] collecting system facts…"
CODENAME="$(. /etc/os-release && echo "${UBUNTU_CODENAME:-}")"
KVER="$(uname -r)"
ARCH="$(dpkg --print-architecture)"

printf "%s\n" "$CODENAME" > "$OUT_DIR/ubuntu_codename.txt"
printf "%s\n" "$KVER"     > "$OUT_DIR/kernel_version.txt"
printf "%s\n" "$ARCH"     > "$OUT_DIR/arch.txt"

echo "[prep] detecting recommended Broadcom driver…"
DRIVER_PKG=""
if command -v ubuntu-drivers >/dev/null 2>&1; then
  DRIVER_PKG="$(ubuntu-drivers devices 2>/dev/null | awk '/recommended/ {print $3}' | head -n1 || true)"
fi
[[ -z "$DRIVER_PKG" ]] && DRIVER_PKG="bcmwl-kernel-source"
printf "%s\n" "$DRIVER_PKG" > "$OUT_DIR/driver_package.txt"

echo "[prep] writing package list (pin exact kernel headers)…"
cat > "$OUT_DIR/packages.txt" <<EOF
$DRIVER_PKG
broadcom-sta-dkms
dkms
build-essential
fakeroot
linux-headers-$KVER
EOF

# blacklist file to avoid conflicts with the wl driver
cat > "$OUT_DIR/blacklist-broadcom.conf" <<'EOF'
blacklist b43
blacklist ssb
blacklist bcma
blacklist brcmsmac
blacklist brcmfmac
EOF

echo
echo "Summary:"
echo "  codename        : $CODENAME"
echo "  kernel version  : $KVER"
echo "  arch            : $ARCH"
echo "  driver package  : $DRIVER_PKG"
echo "Next: copy '$OUT_DIR' to an ONLINE Ubuntu box (same release) and run script 2."
