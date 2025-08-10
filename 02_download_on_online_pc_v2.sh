#!/usr/bin/env bash
set -euo pipefail
REQ_DIR="${1:-offline_requirements}"
BUNDLE_DIR="${2:-offline_debs}"
BUNDLE_TGZ="${3:-wifi-debs.tar.gz}"

[[ -f "$REQ_DIR/packages.txt" ]] || { echo "Missing $REQ_DIR/packages.txt"; exit 1; }

NEED_CODENAME="$(cat "$REQ_DIR/ubuntu_codename.txt")"
HAVE_CODENAME="$(lsb_release -sc 2>/dev/null || true)"
if [[ -n "$NEED_CODENAME" && -n "$HAVE_CODENAME" && "$NEED_CODENAME" != "$HAVE_CODENAME" && "${FORCE:-}" != "1" ]]; then
  echo "Refusing: this machine is '$HAVE_CODENAME' but offline Mac is '$NEED_CODENAME'."
  echo "Use a matching machine or export FORCE=1 if you really want to continue."
  exit 2
fi

sudo apt-get update -y
sudo apt-get install -y apt-rdepends

mkdir -p "$BUNDLE_DIR"

echo "[download] building full dependency closure…"
TMP_ALL="$(mktemp)"
> "$TMP_ALL"
while read -r pkg; do
  [[ -z "$pkg" ]] && continue
  echo "  resolve: $pkg"
  apt-rdepends --show=Depends,PreDepends "$pkg" 2>/dev/null \
    | awk '/^[a-z0-9][a-z0-9+.-]*$/{print $1}' >> "$TMP_ALL" || true
  echo "$pkg" >> "$TMP_ALL"
done < "$REQ_DIR/packages.txt"

sort -u "$TMP_ALL" > "$BUNDLE_DIR/all_packages.txt"
rm -f "$TMP_ALL"

echo "[download] fetching .deb files (may take a bit)…"
# Use apt-get download (one by one so we keep going on virtual pkgs)
while read -r p; do
  [[ -z "$p" ]] && continue
  echo "  - $p"
  (cd "$BUNDLE_DIR" && apt-get download "$p") || true
done < "$BUNDLE_DIR/all_packages.txt"

DEBS="$(ls "$BUNDLE_DIR"/*.deb 2>/dev/null | wc -l | tr -d ' ')"
echo "[download] gathered $DEBS packages."

echo "[bundle] adding installer assets…"
cp "$REQ_DIR/blacklist-broadcom.conf" "$BUNDLE_DIR"/
cp "$REQ_DIR/driver_package.txt" "$BUNDLE_DIR"/

echo "[bundle] creating tarball: $BUNDLE_TGZ"
tar -C "$BUNDLE_DIR" -czf "$BUNDLE_TGZ" .

echo "Done. Bring '$BUNDLE_TGZ' back to the offline Mac and run script 3."
