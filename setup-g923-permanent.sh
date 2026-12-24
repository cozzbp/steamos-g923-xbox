#!/usr/bin/env bash
# setup-g923-permanent.sh
#
# One-time, zero-DKMS, SteamOS-update-proof setup for the
# Logitech G923 SE (Xbox/PC Edition: 046d:c26d -> 046d:c26e).
#
# Uses ONLY stock SteamOS components (in-kernel hid-logitech-hidpp + built-in
# usb_modeswitch) and registers its /etc files in /etc/atomic-update.conf.d/
# so they survive every SteamOS A/B update automatically.
#
# Optionally installs Oversteer from Flathub for 1-click GUI settings & updates.
#
# Usage:
#   bash setup-g923-permanent.sh [--no-oversteer]

set -euo pipefail

INSTALL_OVERSTEER=1
for arg in "$@"; do
    case "$arg" in
        --no-oversteer) INSTALL_OVERSTEER=0 ;;
        -h|--help) sed -n '2,16p' "$0"; exit 0 ;;
        *) echo "Unknown option: $arg" >&2; exit 2 ;;
    esac
done

log() { printf '\n==> %s\n' "$*"; }
warn() { printf 'WARNING: %s\n' "$*" >&2; }

SUDO=""
[ "$(id -u)" -ne 0 ] && SUDO="sudo"

RELOCK=0
cleanup() {
    if [ "$RELOCK" -eq 1 ] && command -v steamos-readonly >/dev/null 2>&1; then
        log "Re-enabling SteamOS read-only filesystem"
        $SUDO steamos-readonly enable || warn "Could not re-enable steamos-readonly"
    fi
}
trap cleanup EXIT

if ! command -v usb_modeswitch >/dev/null 2>&1; then
    echo "ERROR: usb_modeswitch not found on this system." >&2
    exit 1
fi

# 1. Unlock SteamOS root temporarily if needed (for /etc/atomic-update.conf.d if locked)
if command -v steamos-readonly >/dev/null 2>&1; then
    if $SUDO steamos-readonly status 2>/dev/null | grep -qi "enabled"; then
        log "Temporarily unlocking SteamOS read-only filesystem"
        $SUDO steamos-readonly disable
        RELOCK=1
    fi
fi

# 2. Install mode-switch helper in /etc/logitech-g923/ (persisted across SteamOS updates)
log "Installing /etc/logitech-g923/modeswitch.sh"
$SUDO install -d -m 0755 /etc/logitech-g923
$SUDO tee /etc/logitech-g923/modeswitch.sh >/dev/null <<'EOF'
#!/bin/sh
# Switches Logitech G923 Xbox Edition (046d:c26d) from Xbox console mode
# into PC/HID++ mode (046d:c26e) so stock hid-logitech-hidpp binds it.
set -eu

VID=046d
PID=c26d
MSG=0f00010142

found=0
for dev in /sys/bus/usb/devices/*; do
    [ -e "$dev/idProduct" ] || continue
    [ "$(cat "$dev/idVendor" 2>/dev/null)" = "$VID" ] || continue
    [ "$(cat "$dev/idProduct" 2>/dev/null)" = "$PID" ] || continue
    found=1
    break
done
[ "$found" -eq 1 ] || exit 0

# Release any console driver (e.g. xbox-gip / xone) holding the interfaces
for iface in /sys/bus/usb/devices/*:*.*; do
    [ -e "$iface/../idVendor" ] || continue
    [ "$(cat "$iface/../idVendor" 2>/dev/null)" = "$VID" ] || continue
    [ "$(cat "$iface/../idProduct" 2>/dev/null)" = "$PID" ] || continue
    [ -L "$iface/driver" ] || continue
    drv=$(basename "$(readlink -f "$iface/driver")")
    name=$(basename "$iface")
    echo "$name" > "/sys/bus/usb/drivers/$drv/unbind" 2>/dev/null || true
done

exec usb_modeswitch -v "$VID" -p "$PID" -M "$MSG" -C 0x03 -m 01 -r 81
EOF
$SUDO chmod 0755 /etc/logitech-g923/modeswitch.sh

# 3. Install async SteamOS-safe udev rule (never blocks udev worker on handhelds)
log "Installing /etc/udev/rules.d/99-logitech-g923-xbox.rules"
$SUDO tee /etc/udev/rules.d/99-logitech-g923-xbox.rules >/dev/null <<'EOF'
# Logitech G923 Xbox/PC Edition (046d:c26d -> 046d:c26e)
# 1. Switch out of Xbox console mode asynchronously via systemd-run so USB hotplug never blocks.
ACTION=="add|change", SUBSYSTEM=="usb", ATTR{idVendor}=="046d", ATTR{idProduct}=="c26d", \
  RUN+="/bin/sh -c 'systemd-run --no-block --collect --description=\"Logitech G923 Xbox mode switch\" /etc/logitech-g923/modeswitch.sh >/dev/null 2>&1'"

# 2. Grant desktop user & Flatpak apps (e.g. Oversteer) access to PC-mode G923 (046d:c26e)
SUBSYSTEM=="hidraw", ATTRS{idVendor}=="046d", ATTRS{idProduct}=="c26e", MODE="0666", TAG+="uaccess"
SUBSYSTEM=="usb", ATTR{idVendor}=="046d", ATTR{idProduct}=="c26e", MODE="0666", TAG+="uaccess"
ACTION=="add|change", SUBSYSTEM=="hid", ENV{HID_ID}=="0003:0000046D:0000C26E", \
  RUN+="/bin/sh -c 'for f in range autocenter gain combine_pedals; do [ -e /sys$devpath/$f ] && chmod 0666 /sys$devpath/$f; done'"
EOF

# 4. Register both files with SteamOS atomic-update persistence (SteamOS 3.6+)
if [ -d /etc/atomic-update.conf.d ]; then
    log "Registering files in /etc/atomic-update.conf.d/logitech-g923.conf (survives SteamOS updates)"
    $SUDO tee /etc/atomic-update.conf.d/logitech-g923.conf >/dev/null <<'EOF'
/etc/logitech-g923/modeswitch.sh
/etc/udev/rules.d/99-logitech-g923-xbox.rules
EOF
else
    warn "/etc/atomic-update.conf.d not present on this OS; skipping SteamOS keep-list"
fi

# 5. Reload udev rules & switch an already-plugged-in wheel right now
log "Reloading udev rules and switching any attached G923"
$SUDO udevadm control --reload-rules
$SUDO udevadm trigger
$SUDO /etc/logitech-g923/modeswitch.sh || true

# 6. Optional: install Oversteer GUI from Flathub (auto-updates via Discover)
if [ "$INSTALL_OVERSTEER" -eq 1 ] && command -v flatpak >/dev/null 2>&1; then
    log "Installing Oversteer GUI from Flathub (auto-updates via Discover)"
    flatpak install -y --noninteractive flathub io.github.berarma.Oversteer || \
        warn "Could not install Oversteer from Flathub (offline or Flathub not configured)"
fi

log "Verification"
ls -la /etc/logitech-g923/modeswitch.sh /etc/udev/rules.d/99-logitech-g923-xbox.rules
[ -f /etc/atomic-update.conf.d/logitech-g923.conf ] && cat /etc/atomic-update.conf.d/logitech-g923.conf
lsusb | grep -i 046d || true

cat <<'EOF'

====================================================================
Setup complete! (Zero DKMS — survives SteamOS updates automatically)
====================================================================
Per-game Steam setup (American Truck Simulator):
  1. Properties -> Compatibility -> Force "Proton Experimental"
     (Required for Logitech Force Feedback; Native Linux ATS breaks FFB)
  2. Properties -> Controller -> Disable Steam Input
  3. In-game -> Options -> Controls -> select Logitech G923 & enable Force Feedback
EOF
