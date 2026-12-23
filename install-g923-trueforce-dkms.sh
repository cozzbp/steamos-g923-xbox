#!/usr/bin/env bash
# install-g923-steamos.sh
#
# Full Windows-parity Logitech G923 SE (Xbox/PC Edition: 046d:c26d -> 046d:c26e)
# driver & G HUB-equivalent suite installer for SteamOS / Steam Deck.
#
# Installs:
#   - logitech-trueforce-dkms (hid-logitech-dd kernel module + udev rules + logi-wheel-modeswitch)
#   - logi-wheel-gui & logi-wheel (G HUB-equivalent GUI/TUI, logi-launch, logi-ffb, logi-tf-sim)
#   - usb_modeswitch (automatic Xbox console mode 046d:c26d -> PC mode 046d:c26e)
#   - Matching SteamOS kernel headers (linux-neptune-*-headers)
#   - Modprobe config: g923_xbox_dd_engine=1 (simultaneous FFB + TrueForce + RPM LEDs)
#
# Keep this script in /home/deck/ (which persists across SteamOS A/B updates).
# After any SteamOS system update, simply re-run:
#   bash ~/install-g923-steamos.sh
#
# Usage:
#   bash install-g923-steamos.sh [--keep-unlocked] [--no-gui] [--skip-modeswitch]

set -euo pipefail

KEY_FPR="4B5BDD7802723B289FA934CACD77C00A443B9E79"
KEY_URL="https://github.com/mescon/logitech-trueforce-linux-driver/releases/latest/download/logitech-trueforce-signing-key.asc"
REPO_URL="https://github.com/mescon/logitech-trueforce-linux-driver/releases/latest/download"

KEEP_UNLOCKED=0
INSTALL_GUI=1
RUN_MODESWITCH=1

for arg in "$@"; do
    case "$arg" in
        --keep-unlocked) KEEP_UNLOCKED=1 ;;
        --no-gui) INSTALL_GUI=0 ;;
        --skip-modeswitch) RUN_MODESWITCH=0 ;;
        -h|--help)
            sed -n '2,22p' "$0"
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            exit 2
            ;;
    esac
done

log() { printf '\n==> %s\n' "$*"; }
warn() { printf 'WARNING: %s\n' "$*" >&2; }

if [ "$(id -u)" -ne 0 ]; then
    SUDO="sudo"
else
    SUDO=""
fi

RELOCK_NEEDED=0
cleanup() {
    if [ "$RELOCK_NEEDED" -eq 1 ] && [ "$KEEP_UNLOCKED" -eq 0 ]; then
        if command -v steamos-readonly >/dev/null 2>&1; then
            log "Re-enabling SteamOS read-only root filesystem"
            $SUDO steamos-readonly enable || warn "Could not re-enable steamos-readonly"
        fi
    fi
}
trap cleanup EXIT

KVER="$(uname -r)"
log "Detected kernel: $KVER"
if [ -f /etc/os-release ]; then
    grep -E '^(PRETTY_NAME|VERSION_ID|BUILD_ID)=' /etc/os-release || true
fi

# 1. Unlock SteamOS root filesystem if applicable
if command -v steamos-readonly >/dev/null 2>&1; then
    STATUS="$($SUDO steamos-readonly status 2>/dev/null || true)"
    if echo "$STATUS" | grep -qi "enabled"; then
        log "Disabling SteamOS read-only filesystem temporarily"
        $SUDO steamos-readonly disable
        RELOCK_NEEDED=1
    else
        log "SteamOS read-only filesystem is already disabled"
    fi
fi

# 2. Initialize pacman keyring (SteamOS ships with an empty keyring)
log "Initializing pacman keyring"
$SUDO pacman-key --init
$SUDO pacman-key --populate archlinux
if [ -f /usr/share/pacman/keyrings/holo.gpg ]; then
    $SUDO pacman-key --populate holo
fi

# 3. Trust the signed logitech-trueforce Arch binary repository
log "Importing and verifying logitech-trueforce signing key"
TMPKEY="$(mktemp)"
curl -fsSL "$KEY_URL" -o "$TMPKEY"
ACTUAL_FPR="$(gpg --show-keys --with-colons "$TMPKEY" 2>/dev/null | awk -F: '/^fpr:/ {print $10; exit}')"
if [ "$ACTUAL_FPR" != "$KEY_FPR" ]; then
    rm -f "$TMPKEY"
    echo "ERROR: Signing key fingerprint mismatch!" >&2
    echo "  Expected: $KEY_FPR" >&2
    echo "  Got:      $ACTUAL_FPR" >&2
    exit 1
fi
$SUDO pacman-key --add "$TMPKEY"
$SUDO pacman-key --lsign-key "$KEY_FPR"
rm -f "$TMPKEY"

if ! grep -q '^\[logitech-trueforce\]' /etc/pacman.conf; then
    log "Adding [logitech-trueforce] repository to /etc/pacman.conf"
    printf '\n[logitech-trueforce]\nServer = %s\n' "$REPO_URL" | $SUDO tee -a /etc/pacman.conf >/dev/null
else
    log "[logitech-trueforce] repository already present in /etc/pacman.conf"
fi

# 4. Sync package databases and determine matching kernel headers package
log "Syncing pacman databases"
$SUDO pacman -Sy --noconfirm

HEADERS_PKG=""
KERNEL_PKG=""
EXACT_HEADERS_URL=""
NEPTUNE_SERIES="$(echo "$KVER" | sed -n 's/.*neptune-\([0-9]*\).*/\1/p')"
if [ -n "$NEPTUNE_SERIES" ]; then
    KERNEL_PKG="linux-neptune-${NEPTUNE_SERIES}"
    CANDIDATE="${KERNEL_PKG}-headers"
    if pacman -Si "$CANDIDATE" >/dev/null 2>&1; then
        HEADERS_PKG="$CANDIDATE"
    fi
fi
if [ -z "$HEADERS_PKG" ]; then
    CANDIDATE="$(pacman -Ssq '^linux-neptune-[0-9]+-headers$' 2>/dev/null | tail -n 1 || true)"
    if [ -n "$CANDIDATE" ]; then
        HEADERS_PKG="$CANDIDATE"
        KERNEL_PKG="${CANDIDATE%-headers}"
    elif pacman -Si linux-headers >/dev/null 2>&1; then
        HEADERS_PKG="linux-headers"
        KERNEL_PKG="linux"
    fi
fi

# Check if the repo's headers version matches the currently running kernel package.
# On SteamOS, a point-release image can be slightly behind the jupiter repo tip,
# causing DKMS to miss /usr/lib/modules/$(uname -r)/build if we install mismatched headers.
if [ -n "$HEADERS_PKG" ] && [ -n "$KERNEL_PKG" ] && pacman -Q "$KERNEL_PKG" >/dev/null 2>&1; then
    INSTALLED_KPKG_VER="$(pacman -Q "$KERNEL_PKG" | awk '{print $2}')"
    INSTALLED_HPKG_VER="$(pacman -Q "$HEADERS_PKG" 2>/dev/null | awk '{print $2}' || true)"
    REPO_HPKG_VER="$(pacman -Si "$HEADERS_PKG" | awk -F': ' '/^Version/ {print $2; exit}')"
    REPO_NAME="$(pacman -Si "$HEADERS_PKG" | awk -F': ' '/^Repository/ {print $2; exit}')"
    if [ "$INSTALLED_HPKG_VER" = "$INSTALLED_KPKG_VER" ]; then
        log "Exact matching kernel headers ($INSTALLED_HPKG_VER) already installed"
        EXACT_HEADERS_URL="ALREADY_INSTALLED"
    elif [ "$INSTALLED_KPKG_VER" != "$REPO_HPKG_VER" ]; then
        log "Kernel package ($INSTALLED_KPKG_VER) differs from repo headers ($REPO_HPKG_VER); locating exact matching headers"
        SERVER_URL="$(pacman-conf -r "$REPO_NAME" Server 2>/dev/null | head -n 1 || true)"
        if [ -n "$SERVER_URL" ]; then
            ARCH="$(uname -m)"
            TRY_URL="${SERVER_URL}/${HEADERS_PKG}-${INSTALLED_KPKG_VER}-${ARCH}.pkg.tar.zst"
            if curl -fsI "$TRY_URL" >/dev/null 2>&1; then
                EXACT_HEADERS_URL="$TRY_URL"
                log "Found exact matching headers: $EXACT_HEADERS_URL"
            else
                warn "Exact headers not found at $TRY_URL; falling back to repo version"
            fi
        fi
    fi
fi

# 5. Install kernel headers, dkms, usb_modeswitch, driver, and userspace apps
PKGS=(usb_modeswitch dkms logitech-trueforce-dkms)
if [ -n "$HEADERS_PKG" ] && [ -z "$EXACT_HEADERS_URL" ]; then
    PKGS=("$HEADERS_PKG" "${PKGS[@]}")
fi
if [ "$INSTALL_GUI" -eq 1 ]; then
    PKGS+=(logi-wheel-gui)
else
    PKGS+=(logi-wheel)
fi

if [ -n "$EXACT_HEADERS_URL" ] && [ "$EXACT_HEADERS_URL" != "ALREADY_INSTALLED" ]; then
    log "Installing exact matching kernel headers from Valve CDN"
    $SUDO pacman -U --noconfirm "$EXACT_HEADERS_URL"
fi

log "Installing packages: ${PKGS[*]}"
$SUDO pacman -S --needed --noconfirm "${PKGS[@]}"

# 6. Ensure DKMS module is built and installed for the running kernel
log "Verifying DKMS build for kernel $KVER"
if ! modinfo -k "$KVER" hid-logitech-dd >/dev/null 2>&1; then
    DKMS_DIR="$(ls -d /usr/src/logitech-trueforce-* 2>/dev/null | sort -V | tail -n 1 || true)"
    if [ -n "$DKMS_DIR" ]; then
        DKMS_VER="$(basename "$DKMS_DIR" | sed 's/^logitech-trueforce-//')"
        $SUDO dkms install "logitech-trueforce/${DKMS_VER}" -k "$KVER"
    else
        $SUDO dkms autoinstall -k "$KVER"
    fi
fi
$SUDO depmod -a "$KVER"

# 7. Configure G923 Xbox force engine (simultaneous full FFB + TrueForce + RPM LEDs)
log "Configuring /etc/modprobe.d/logitech-trueforce.conf (g923_xbox_dd_engine=1)"
echo 'options hid-logitech-dd g923_xbox_dd_engine=1' | $SUDO tee /etc/modprobe.d/logitech-trueforce.conf >/dev/null

# 8. Reload udev rules & load hid-logitech-dd
log "Reloading udev rules and loading hid-logitech-dd"
$SUDO udevadm control --reload-rules
$SUDO udevadm trigger
$SUDO modprobe -r hid-logitech-dd 2>/dev/null || true
$SUDO modprobe hid-logitech-dd

# 9. Switch an already-attached G923 Xbox out of console mode if present
if [ "$RUN_MODESWITCH" -eq 1 ] && command -v logi-wheel-modeswitch >/dev/null 2>&1; then
    log "Checking for attached G923 Xbox in console mode (046d:c26d)"
    $SUDO logi-wheel-modeswitch || true
fi

# 10. Verification summary
log "Verification"
modinfo -k "$KVER" hid-logitech-dd | head -n 6
lsmod | grep -E '^hid_logitech_dd\b' || warn "hid_logitech_dd not listed in lsmod"
if [ -r /sys/module/hid_logitech_dd/parameters/g923_xbox_dd_engine ]; then
    echo "g923_xbox_dd_engine = $(cat /sys/module/hid_logitech_dd/parameters/g923_xbox_dd_engine)"
fi
for bin in logi-wheel logi-wheel-gui logi-launch logi-ffb logi-tf-sim logi-wheel-modeswitch usb_modeswitch; do
    if command -v "$bin" >/dev/null 2>&1; then
        printf '  [OK] %s -> %s\n' "$bin" "$(command -v "$bin")"
    else
        printf '  [MISSING] %s\n' "$bin"
    fi
done
logi-wheel --version 2>&1 || true

cat <<'EOF'

====================================================================
Logitech G923 SE (Xbox/PC) SteamOS driver installation complete!
====================================================================
Next steps for each racing game in Steam:
  1. Right-click game -> Properties -> General -> Launch Options:
       logi-launch %command%
  2. Properties -> Controller -> Disable Steam Input
  3. Open "logi-wheel-gui" (or run "logi-wheel" in terminal) to set
     rotation range, FFB strength, RPM shift lights, and game relays.

After a SteamOS system update, re-run this script to restore /usr.
EOF
