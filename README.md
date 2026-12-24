# SteamOS / Steam Deck Support for Logitech G923 SE (Xbox/PC Edition)

One-command, update-proof setup for the **Logitech G923 SE Xbox/PC Edition** (`046d:c26d` → `046d:c26e`) on **SteamOS / Steam Deck**.

## Quick Install (Recommended — Zero DKMS, Survives SteamOS Updates)

Uses SteamOS's built-in `hid-logitech-hidpp` kernel driver and built-in `usb_modeswitch`, registers the udev rule in `/etc/atomic-update.conf.d/` so it **survives every SteamOS update automatically**, and installs **Oversteer** from Flathub.

In Steam Deck **Desktop Mode**, open **Konsole** and run:

```bash
curl -fsSL https://raw.githubusercontent.com/cozzbp/steamos-g923-xbox/main/setup-g923-permanent.sh | bash
```

*(If you have never set a sudo password on your Steam Deck, run `passwd` in Konsole first.)*

### One-Time Game Setup (American Truck Simulator & other sims)
1. In Steam, open ATS → **Properties** → **Compatibility** → force **Proton Experimental** (recommended for Force Feedback).
2. In Steam, open ATS → **Properties** → **Controller** → **Disable Steam Input**.
3. *(Optional)* Install the pre-configured G923 + 3-pedal + 6-speed/R H-shifter `controls.sii` into all local ATS profiles:

```bash
curl -fsSL https://raw.githubusercontent.com/cozzbp/steamos-g923-xbox/main/install-ats-controls.sh | bash
```

### What Works Out of the Box
- Automatic Xbox → PC mode switching (`046d:c26d` → `046d:c26e`) on plug-in and boot (async `systemd-run`, safe for Steam Deck/handheld internal USB controllers).
- 900° 16-bit steering, gas/brake/clutch pedals (proper orientation), D-pad, buttons, paddles, dial, and shifter.
- Full 10-effect Linux Force Feedback (`constant`, `spring`, `damper`, `friction`, `inertia`, `periodic`, `ramp`, `rumble`, `gain`, `autocenter`).
- Survives SteamOS A/B system updates automatically via `/etc/atomic-update.conf.d/logitech-g923.conf`.

---

## Optional: Full TrueForce + RPM Shift Lights + Dynamic Rotation Range (DKMS)

If you also want **TrueForce haptics**, **RPM shift-indicator LEDs (`::RPM1`–`::RPM5`)**, and **adjustable rotation range below 900°** (via [`mescon/logitech-trueforce-linux-driver`](https://github.com/mescon/logitech-trueforce-linux-driver) + `logi-wheel-gui`):

```bash
curl -fsSL https://raw.githubusercontent.com/cozzbp/steamos-g923-xbox/main/install-g923-trueforce-dkms.sh | bash
```

> **Note:** Because SteamOS updates replace `/usr`, re-run this DKMS script after major SteamOS OS updates. The script automatically detects SteamOS kernel/header version skew and fetches the exact matching `linux-neptune-*-headers` package from Valve's CDN.
