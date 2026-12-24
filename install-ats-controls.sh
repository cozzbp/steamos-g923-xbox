#!/usr/bin/env bash
# install-ats-controls.sh
# Installs the Logitech G923 SE (Xbox/PC) + 3-pedal + 6-speed/R H-shifter
# American Truck Simulator controls.sii into every ATS profile found on SteamOS,
# and checks whether ATS is running via Proton (required for Force Feedback).
set -euo pipefail

RAW_URL="https://raw.githubusercontent.com/cozzbp/steamos-g923-xbox/main/ats/controls.sii"
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT

echo "==> Downloading G923 ATS controls.sii"
curl -fsSL "$RAW_URL" -o "$TMP"

PROTON_ROOT="$HOME/.local/share/Steam/steamapps/compatdata/270880/pfx/drive_c/users/steamuser/Documents/American Truck Simulator"
NATIVE_ROOT="$HOME/.local/share/American Truck Simulator"

install_into_root() {
    local root="$1"
    local label="$2"
    INSTALLED_COUNT=0
    for sub in steam_profiles profiles; do
        [ -d "$root/$sub" ] || continue
        for prof in "$root/$sub"/*; do
            [ -d "$prof" ] || continue
            if [ -f "$prof/controls.sii" ]; then
                cp -f "$prof/controls.sii" "$prof/controls.sii.bak"
            fi
            cp -f "$TMP" "$prof/controls.sii"
            echo "  [OK] ($label) $prof/controls.sii"
            INSTALLED_COUNT=$((INSTALLED_COUNT + 1))
        done
    done
}

PROTON_COUNT=0
NATIVE_COUNT=0

if [ -d "$PROTON_ROOT" ]; then
    install_into_root "$PROTON_ROOT" "Proton"
    PROTON_COUNT=$INSTALLED_COUNT
fi
if [ -d "$NATIVE_ROOT" ]; then
    install_into_root "$NATIVE_ROOT" "Native Linux"
    NATIVE_COUNT=$INSTALLED_COUNT
fi

TOTAL=$((PROTON_COUNT + NATIVE_COUNT))
if [ "$TOTAL" -eq 0 ]; then
    echo "No existing ATS profiles found yet. Launch ATS once to create/sync your profile, then re-run this script." >&2
    exit 1
fi

echo "==> Updated $TOTAL ATS profile(s) (Proton: $PROTON_COUNT, Native Linux: $NATIVE_COUNT)."

if [ "$PROTON_COUNT" -eq 0 ]; then
    cat <<'EOF'

====================================================================
WARNING: Proton ATS prefix not found (only Native Linux detected)!
====================================================================
On Steam Deck / SteamOS, the Native Linux build of ATS breaks
Logitech Force Feedback and uses Linux evdev IDs instead of the
Windows DirectInput (di8) IDs in controls.sii.

To fix Force Feedback and use these bindings:
  1. Steam -> American Truck Simulator -> Properties -> Compatibility
     -> Check "Force the use of a specific Steam Play compatibility tool"
     -> Select "Proton Experimental"
  2. Steam -> American Truck Simulator -> Properties -> Controller
     -> Disable Steam Input
  3. Launch ATS once (so Proton creates your profile folder), then
     re-run this script!
EOF
fi
