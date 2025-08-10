#!/usr/bin/env bash
set -euo pipefail

REQ_DIR="${1:-offline_requirements}"
BUNDLE_DIR="${2:-offline_debs}"
BUNDLE_TGZ="${3:-wifi-debs.tar.gz}"

if [[ ! -f "$REQ_DIR/packages.txt" ]]; then
  echo "ERROR: '$REQ_DIR/packages.txt' not found. Provide the offline_requirements dir from step 1."
  exit 1
fi

CODENAME_NEED="$(cat "$REQ_DIR/ubuntu_codename.txt" 2>/dev/null || true)"
if [[ -n "$CODENAME_NEED" && -x /usr/bin/lsb_release ]]; then
  CODENAME_HAVE="$(lsb_release -sc)"
  if [[ "$CODENAME_HAVE" != "$CODENAME_NEED" ]]; then
    echo "WARNING: Codename mismatch. Need '$CODENAME_NEED', but this machine is '$CODENAME_HAVE'."
    echo "Proceeding anyway, but package versions may not match perfectly."
    echo
  fi
fi

echo "[1/5] Ensuring helper tools..."
sudo apt-get update -y
# apt-rdepends is great for pulling full dependency trees
sudo apt-get install -y apt-rdepends

mkdir -p "$BUNDLE_DIR"

echo "[2/5] Building full dependency list..."
mapfile -t BASE_PKGS < "$REQ_DIR/packages.txt"

# Collect dependencies (Depends + PreDepends), exclude virtual packages when possible.
TMP_ALL_PKGS="$(mktemp)"
> "$TMP_ALL_PKGS"

for pkg in "${BASE_PKGS[@]}"; do
  echo "  - resolving deps for: $pkg"
  # apt-rdepends outputs package names on their own lines; filter to actual names
  apt-rdepends --show=Depends,PreDepends "$pkg" 2>/dev/null \
    | awk '/^[a-z0-9][a-z0-9+.-]*$/ {print $1}' \
    >> "$TMP_ALL_PKGS" || true
  echo "$pkg" >> "$TMP_ALL_PKGS"
done

sort -u "$TMP_ALL_PKGS" > "$BUNDLE_DIR/all_packages.txt"
rm -f "$TMP_ALL_PKGS"

echo "[3/5] Downloading .deb files to: $BUNDLE_DIR"
# Some package names may be virtual; apt-get download will skip those with an error.
# That's okay as their providers will be pulled via other concrete deps.
while read -r p; do
  if [[ -n "$p" ]]; then
    echo "  - $p"
    # apt-get download places .debs in CWD
    (cd "$BUNDLE_DIR" && apt-get download "$p") || true
  fi
done < "$BUNDLE_DIR/all_packages.txt"

echo "[4/5] Sanity check"
DEB_COUNT="$(find "$BUNDLE_DIR" -maxdepth 1 -type f -name '*.deb' | wc -l | tr -d ' ')"
echo "  Downloaded $DEB_COUNT .deb files."

echo "[5/5] Creating bundle: $BUNDLE_TGZ"
tar -C "$BUNDLE_DIR" -czf "$BUNDLE_TGZ" .

echo "Done."
echo "Copy '$BUNDLE_TGZ' back to the offline Mac and run script 3."
