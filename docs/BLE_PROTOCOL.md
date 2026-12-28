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

## Capture 2026-12-25 (nRF52840, 30 s, sensor lying still, Z up) — `recordings/cap_20261225_nrf_static.json`
Tool: `tools/ble_capture.py [seconds] [name]` (capture + analysis).

**Timing — no FIFO dump.** One notification every **90 ms** (min 88, max 136), steady from the first packet; no back-to-back bursts and no backlog at connect. A FIFO-draining sensor would show bursts or a fast catch-up at connection start — neither happens. It looks like *print-and-wait*: the firmware writes a piece, the BLE stack sends it, the next piece follows ~2 connection events later (BlueZ interval likely ~45 ms → 90 ms; occasional 135 ms = one event missed).
→ Throughput is capped by the link pacing: 3 packets per line → **one reading every ~270 ms ≈ 3.7 Hz**. A shorter connection interval (iPhone typically 30 ms) may raise it — to verify.

**Structure.** Each reading = `print(23-char string)` (sent as 20 + 3 bytes) then a separate `"\r\n"` (2 bytes). The 23-char cap fits a `char buf[24]` + `snprintf` truncation: `AX,0.072,AY,0.010,AZ,1.` — the AZ value is cut after its sign and integer digit.

**Losses ≈ 12 %.** Whole pieces disappear (not corrupted): 7/108 lines lost the 3-byte piece (`…,AZ` then CRLF), 6/108 lost the CRLF so two readings merged (`…AZ,1.AX,0.074,…`). Pieces are dropped rather than queued → the firmware's TX buffer discards when busy (again: not a growing FIFO).

**Values.** AX/AY resolution 0.001 g, noise sd ≈ 0.001–0.002 g at rest; repeated identical values are just quantisation, not stale data. Latency to motion **not measured yet** (sensor wasn't moved).

**App consequences (parser + engine)**
- Parse the byte stream with a regex over *all* bytes (`AX,(n),AY,(n)(,AZ,?(partial))?`), not by line → recovers merged readings (113 readings from 108 "lines").
- AZ: use only the **sign** (and integer digit if present); rebuild magnitude as `|AZ| = sqrt(max(0, 1 − AX² − AY²))` (static, 1 g). Checked: mean 0.997 vs fragment `1.`. Valid while quasi-static, which is exactly the posture case; during motion the motion gate ignores the data anyway.
- Treat the stream as ~3.7 Hz irregular; time-stamp on arrival; filters must use real dt.
- Tilt (pitch/roll) from AX/AY is fully usable; the swing low-pass will be coarse at 3.7 Hz (Nyquist ≈ 1.8 Hz, pendulum ≈ 0.7–1 Hz → still resolvable, just barely).

### Capture 2026-12-25 #2 (motion test attempt, 45 s, `recordings/cap_20261225_130753.json`)
- Same pacing: 90 ms/packet, 3.66 readings/s, 156/166 lines clean.
- **AZ can vanish completely**: with AX and AY both negative the line `AX,-0.090,AY,-0.121,` fills 20 bytes and the
  3-byte piece is just `AZ,` — no digits, **no sign**. So AZ sign is only available when the string happens to be short.
  Parser must treat AZ as optional and assume the last known / calibrated Z sign (pendant hangs upright).
- Values barely moved: AX/AY changed by ≤0.07 g (≈2–4° tilt) between 16–25 s, then settled at a new rest
  (tilt 8.7° → 6.3°). No reading came close to a shake (>0.3 g change). Either the sensor was not really
  moved, or the **firmware heavily smooths / averages** the output. Needs a repeat with a deliberate 90° flip.

1. **Motion test (repeat)**: still 10 s → flip 90° and hold 10 s → hard shake 10 s, to measure latency and whether values follow movement.
2. **Connection interval test**: set BlueZ min/max interval to 7.5–15 ms (needs root: `/sys/kernel/debug/bluetooth/hci0/conn_min_interval` / `conn_max_interval`, units 1.25 ms) and recapture. If the rate rises, the cap is the link pacing; if not, the firmware has a fixed delay.
3. Same capture on the ESP32-C6 (`SmartHealth-FullTest`).

## Format v1 — implemented in XIAO firmware 0.2.0 (2026-12-28)
Binary, little-endian, **one 16-byte notification** per sample, **25 Hz** default (`RATE 50` → 50 Hz), fits MTU 23:
| bytes | field | type | unit |
|---|---|---|---|
| 0–1 | seq | uint16 | wraps; counts only while a phone is connected → a gap = real loss |
| 2–7 | ax, ay, az | int16 ×3 | mg (IMU ±4 g, 0.122 mg/LSB) |
| 8–13 | gx, gy, gz | int16 ×3 | 0.1 °/s (IMU ±245 dps) |
| 14 | battery | uint8 | % (255 = unknown / no battery) |
| 15 | flags | uint8 | bit0 = charging, bit1 = motor running (0.2.1+, samples may be disturbed), bit2 = IMU fault (0.2.1+), bit7 = 1 (format marker) |

IMU: LSM6DS3 ODR 52 Hz, AA filter 50 Hz, read at 50 Hz, 2 readings averaged per 25 Hz sample.
Advertised name `SmartHealth-XIAO-<last 4 hex of MAC>`, NUS service in the advert. DIS: manufacturer "Postura",
model "XIAO nRF52840 Sense", firmware rev = FW_VERSION. BAS = measured battery %.

### Commands (phone → pendant, RX `6e400002`)
ASCII, one per write (or `\n`-terminated), case-insensitive. Replies are ASCII lines on TX (never bit7 set, so they
can't be mistaken for a v1 packet; may arrive split over several notifications). Same commands work over USB serial
(`pio device monitor -b 115200`). Laptop tool: `tools/pendant.py`.
| command | reply | notes |
|---|---|---|
| `INFO?` | `INFO fw=0.2.1 hw=xiao-sense name=… rate=25 stream=1 vibpin=D7 imu=ok` | |
| `BAT?` | `BAT mv=3912 pct=71 chg=1` | pct -1 = no battery (<2.5 V) |
| `STREAM 0\|1` | `OK STREAM 1` | pause/resume samples |
| `RATE 25\|50` | `OK RATE 25` | |
| `VIB <ms> [repeat] [duty%]` | `OK VIB 300 1 100` | ms ≤ 2000, repeat ≤ 5, duty 10–100 (100 Hz soft PWM); `VIB 0` stops; newest command wins; auto-off on disconnect. `ERR VIB no motor pin` until VIBPIN set |
| `VIBPIN <0-10>\|NONE`, `VIBPIN?` | `OK VIBPIN 3` | header pin of the motor driver (saved in flash) |
| `VIBDUTY <10-100>` | `OK VIBDUTY 80` | default strength (saved) |
| `VIBSCAN` | `VIBSCAN D0` … `OK VIBSCAN done` | pulses D0..D10 for 0.4 s each (~22 s) to find the motor pin |
| `CAL` | `OK CAL x y z` | store current (smoothed) gravity as the "good posture" reference (saved) |
| `ALERT <deg> <sec> [ALWAYS]`, `ALERT OFF`, `ALERT?` | `ALERT OFFLINE deg=20 sec=10 cal=1 angle=4.2` | pendant-side buzz when tilted > deg for sec (gyro-gated, 60 s cooldown). Default mode only while **no phone** is connected; ALWAYS for bench tests |

App parser must keep supporting the legacy ASCII format (reassemble on `\r\n`) until both boards are reflashed.
