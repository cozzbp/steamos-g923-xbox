#!/usr/bin/env bash
# install-ats-controls.sh
# Installs the Logitech G923 SE (Xbox/PC) + 3-pedal + 6-speed/R H-shifter
# American Truck Simulator controls.sii into every ATS profile found on SteamOS.
set -euo pipefail

RAW_URL="https://raw.githubusercontent.com/cozzbp/steamos-g923-xbox/main/ats/controls.sii"
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT

echo "==> Downloading G923 ATS controls.sii"
curl -fsSL "$RAW_URL" -o "$TMP"

ATS_ROOTS=(
    "$HOME/.local/share/Steam/steamapps/compatdata/270880/pfx/drive_c/users/steamuser/Documents/American Truck Simulator"
    "$HOME/.local/share/American Truck Simulator"
)

INSTALLED=0
for root in "${ATS_ROOTS[@]}"; do
    for sub in steam_profiles profiles; do
        [ -d "$root/$sub" ] || continue
        for prof in "$root/$sub"/*; do
            [ -d "$prof" ] || continue
            if [ -f "$prof/controls.sii" ]; then
                cp -f "$prof/controls.sii" "$prof/controls.sii.bak"
            fi
            cp -f "$TMP" "$prof/controls.sii"
            echo "  [OK] Installed to: $prof/controls.sii"
            INSTALLED=$((INSTALLED + 1))
        done
    done
done

if [ "$INSTALLED" -eq 0 ]; then
    echo "No existing ATS profiles found yet. Launch ATS once to create/sync your profile, then re-run this script." >&2
    exit 1
fi

echo "==> Done! Updated $INSTALLED ATS profile(s)."
