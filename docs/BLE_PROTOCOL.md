# BLE protocol & sensor hardware

Source: nRF Connect screenshots in `blechar/` + live sniff from Ubuntu on 2026-12-24 (`tools/ble_sniff.py`, read-only).

## Devices
| Board | Adv. name | Address seen | Notes |
|---|---|---|---|
| nRF52840 | `SmartHealth-nRF52840` | D5:58:62:EE:37:3B | sniffed OK |
| ESP32-C6 | `SmartHealth-FullTest` | — | not powered during sniff; TX also has Read |

Both expose **Nordic UART Service (NUS)** only (no standard Battery Service seen):
- Service `6E400001-B5A3-F393-E0A9-E50E24DCCA9E`
- TX `6E400003-…` **Notify** (sensor → phone)  (ESP32: Read + Notify)
- RX `6E400002-…` Write / Write-without-response (phone → sensor; currently unused)

App filter: scan for name prefix `SmartHealth` and/or service UUID 6E400001.

## Current wire format (nRF52840, as observed)
ASCII CSV, one line per reading, each line split into 3 notifications (MTU 23 → 20-byte payloads):
```
"AX,0.280,AY,-0.012,A"   20 B
"Z,-"                     3 B
"\r\n"                    2 B     ← the "0D0A" nRF Connect shows (last packet only)
```
Units look like **g** (|AX|≈0.28, |AY|≈0.02 at rest).

### Firmware problems found (blocking good posture detection)
1. **AZ value truncated** — every line stops at exactly 23 bytes (`AX,…,AY,…,AZ,-` or `…,AZ,-0`); the number is lost.
   Likely a too-small format buffer or truncation to MTU. Not fixable app-side.
2. **Rate ≈ 3.7 lines/s** — need 25–50 Hz to filter pendant swing.
3. **No gyro** sent.
4. Linux/BlueZ kept MTU 23 even after requesting exchange; iOS will negotiate ~185, but don't rely on large MTU.

## Proposed format v1 (pending firmware owner OK — see DECISIONS.md D-007)
Binary, little-endian, **one 16-byte notification** per sample at 25–50 Hz (fits MTU 23):
| bytes | field | type | unit |
|---|---|---|---|
| 0–1 | seq | uint16 | wraps; detects drops |
| 2–7 | ax, ay, az | int16 ×3 | mg |
| 8–13 | gx, gy, gz | int16 ×3 | 0.1 °/s |
| 14 | battery | uint8 | % (255 = unknown) |
| 15 | flags | uint8 | bit0 = charging, bit7 = format version marker |

Optional RX commands (ASCII, 1 line): `RATE 25|50`, `STREAM 0|1`, `INFO?` → replies `FW x.y.z` on TX.
App parser must keep supporting the legacy ASCII format (reassemble on `\r\n`) until both boards are reflashed.
