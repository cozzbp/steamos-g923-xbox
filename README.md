# SteamOS / Steam Deck Support for Logitech G923 SE (Xbox/PC Edition)

One-command, update-proof setup for the **Logitech G923 SE Xbox/PC Edition** (`046d:c26d` → `046d:c26e`) on **SteamOS / Steam Deck**.

## 1. Install Wheel Support (One-Time, Survives SteamOS Updates)

In Steam Deck **Desktop Mode → Konsole**, run:

```bash
curl -fsSL https://raw.githubusercontent.com/cozzbp/steamos-g923-xbox/main/setup-g923-permanent.sh | bash
```

*(If you have never set a sudo password on your Steam Deck, run `passwd` in Konsole first.)*

Uses SteamOS's built-in `hid-logitech-hidpp` kernel driver and built-in `usb_modeswitch`, registers the udev rule in `/etc/atomic-update.conf.d/` so it **survives every SteamOS update automatically**, and installs **Oversteer** from Flathub.

---

## 2. American Truck Simulator Setup (Steam Deck)

1. **Force Proton Experimental** *(required for Logitech Force Feedback — Native Linux ATS breaks FFB)*:
   Steam → **American Truck Simulator** → **Properties** → **Compatibility** → check **Force the use of a specific Steam Play compatibility tool** → **Proton Experimental**.
2. **Disable Steam Input**:
   In the same **Properties** menu → **Controller** → **Disable Steam Input**.
3. **Launch ATS once & exit** (so Proton creates `compatdata/270880` and syncs your Steam Cloud profile).
4. **Install the pre-configured G923 + 3-pedal + 6-speed/R H-shifter `controls.sii`** in **Konsole**:

```bash
curl -fsSL https://raw.githubusercontent.com/cozzbp/steamos-g923-xbox/main/install-ats-controls.sh | bash
```

5. Plug in the G923 wall power brick + USB to your dock, launch ATS, and drive.

### Pre-Configured ATS Controls (`ats/controls.sii`)

| Control | Action |
|---|---|
| **Wheel (900°)** | Steering (linear 1:1, `0%` deadzone) |
| **3 Pedals** | Gas, Brake, Clutch (`2%` deadzone) |
| **H-Shifter (1–6 + Push-Down R)** | Range Gears 1–6 & Reverse |
| **X** | Range Toggle (1–6 ↔ 7–12) |
| **Left / Right Paddles** | Left / Right Turn Signals |
| **D-Pad Left / Right / Up / Down** | Look Left / Right / Up / Center |
| **A / B / Y** | Activate / Parking Brake / Headlights |
| **Menu / View** | Engine Start-Stop / Cycle Camera |
| **`+` / `-`** | Cruise Control Speed Up / Down |
| **Red Dial (Right / Left / Push)** | Retarder Up / Down / Cruise Control On-Off |
| **RSB / LSB** | Engine Brake (Jake Brake) / Wipers |

---

## Optional: Full TrueForce + RPM Shift Lights + Custom Rotation Range (DKMS)

If you also want **TrueForce haptics**, **RPM shift-indicator LEDs (`::RPM1`–`::RPM5`)**, and **adjustable rotation range below 900°** (via [`mescon/logitech-trueforce-linux-driver`](https://github.com/mescon/logitech-trueforce-linux-driver) + `logi-wheel-gui`):

```bash
curl -fsSL https://raw.githubusercontent.com/cozzbp/steamos-g923-xbox/main/install-g923-trueforce-dkms.sh | bash
```

> **Note:** Because SteamOS updates replace `/usr`, re-run this DKMS script after major SteamOS OS updates. It automatically detects SteamOS kernel/header version skew and fetches the exact matching `linux-neptune-*-headers` package from Valve's CDN.
