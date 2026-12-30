# Firmware plan — Postura pendants (XIAO nRF52840 Sense + XIAO ESP32-C6)

**Since 0.4.0 (2026-12-29, D-029) both pendants share one core: `pendant_core/`** (posture engine + `cfgDefs[]`,
commands, TX queue, settings blob, motor patterns, sensor loop, battery %). A board only implements the hooks in
`pendant_core/include/pendant_board.h` (+ `pendant_port.h`): `XIAO/src/board.cpp` (Arduino/Bluefruit) and
`ESP32/src/board.cpp` + `ble.c` (ESP-IDF/NimBLE). Change behaviour once in the core, rebuild **both**:
`cd XIAO && ~/.platformio/penv/bin/pio run` · `cd ESP32 && ~/.platformio/penv/bin/pio run`. Section "ESP32-C6" below.

Source: `XIAO/` (user's own code; original = git commit `17bd953 ADD XIAO`). The company-flashed firmware on the
sniffed `SmartHealth-nRF52840` was incomplete → replaced by this code (D-025).
Build: `cd XIAO && ~/.platformio/penv/bin/pio run` (PlatformIO already installed on the dev machine, platform
`maxgerhardt/platform-nordicnrf52`, board `xiaoblesense_adafruit`). Flash: `pio run -t upload` (double-tap reset if needed).

## Answers from the user (2026-12-28)
- **Q1** XIAO code is the user's own → free to modify. The company's flashed code was incomplete.
- **Q2** It is a **vibration motor** — should buzz when posture passes the threshold.
- **Q3** Motor pin **unknown** (no pinout). A battery is fitted but works improperly (cause unknown).
- **Q4** Keep `SmartHealth` prefix this phase (POSTURA maybe later).
- **Q5** ESP32-C6 will use the same protocol later; focus on nRF first.

## Hardware handoff docs (company, Rev 1.0, 2026-09-19) — `docs/doc-nrf.pdf`, `docs/doc-esp32.pdf` (Thai)
| | Set 2: XIAO nRF52840 Sense (this firmware) | Set 1: XIAO ESP32-C6 + MPU-6050 (later) |
|---|---|---|
| IMU | onboard LSM6DS3TR-C, Wire1, 0x6A, power P1.08, INT1 P0.11 | external MPU-6050, I²C D4/GPIO22 SDA, D5/GPIO23 SCL, 0x68 (AD0 low) / 0x69; WHO_AM_I 0x68; proto ±16 g (2048 LSB/g) |
| Motor | **D7 / P1.12 → AO3400A gate via resistor** (use `D7`, not GPIO 7) | **D7 / GPIO17** → AO3400A gate |
| Battery | Li-Po 1S 3.7 V **400 mAh, cell code 402530**; charger BQ25101 onboard | same cell |
| Other | RGB **active-low**, turn off + no autoConnLed (optional 60 ms blink / 60 s); mic must stay off (privacy) | Wi-Fi off, BLE only; motor pin OUTPUT LOW first thing at boot |

Firmware requirements in the docs (status in 0.2.1): motor never on GPIO directly ✅ (MOSFET); limit on-time/duty ✅;
motor fail-safe when software hangs ✅ (8 s hardware watchdog fed by the sensor task); motor pin LOW first at boot ✅;
IMU begin() check + report ✅ (`INFO? imu=`, flags bit2); MOTOR_ACTIVE flag so the app can ignore disturbed samples ✅
(flags bit1); LEDs off ✅; mic unpowered ✅; low-battery alert / BLE-disconnect alert / brownout / IMU self-test ⏳;
bonding + encryption, no personal data in advert ⏳ (name has no personal data). Not a medical device; don't charge while worn.

## Hardware facts (from the Seeed variant files)
| Part | Pin | Notes |
|---|---|---|
| LSM6DS3TR-C | Wire1 SDA P0.07 / SCL P0.27, power P1.08 (D15), INT1 P0.11 (D18) | lib redefines `Wire` → `Wire1` |
| VBAT | P0.31 (`PIN_VBAT`=32) via 1 M/510 k divider | enable P0.14 (`VBAT_ENABLE`) **LOW** (Seeed: keep it low) |
| Charger BQ25101 | ~CHG P0.17 (D23, low = charging), HICHG P0.13 (D22) | HICHG floating/high = **50 mA**, LOW = 100 mA. Any USB port (≥500 mA) is enough. 400 mAh ≈ 8–9 h @50 mA |
| Header | D0–D10 = P0.02, P0.03, P0.28, P0.29, P0.04, P0.05, P1.11, P1.12, P1.13, P1.14, P1.15 | **motor = D7 (P1.12)** per doc-nrf |
| LEDs | red P0.26, blue P0.06 (BLE conn LED), green P0.30 | |

Motor must be behind a transistor/driver (coin motor 60–100 mA vs ~15 mA GPIO).

## Review of the original code (2026-12-27)
JSON line `{"ax":…,"gz":…}` ~10 Hz, 2 decimals; IMU lib defaults ±16 g / ±2000 dps / 416 Hz; globals shared between
tasks (race), queue carried an unused `millis()`; no seq; DIS placeholder; BAS fixed 100; no RX; no vibration; always on;
`DEVICE_NAME "XIAO GREEN"` hard-coded inside the vendored `lib/Bluefruit52Lib/src/bluefruit.h`; `test/demo.py` stale.

## Status of the modifications
| # | Item | Status |
|---|---|---|
| F1 | Sample struct through the queue, `seq`; IMU ±4 g / ±245 dps, ODR 52 Hz, BW 50; 12-byte burst read at 50 Hz, 2-avg → **binary v1 25 Hz** (`RATE 50`); JSON only on USB serial with `-DDEBUG_SERIAL`; conn interval 15–30 ms | ✅ built 2026-12-28, **not yet flashed/tested** |
| F2 | Name `SmartHealth-XIAO-<mac4>`; DIS Postura / XIAO nRF52840 Sense / FW_VERSION; battery mV→% from VBAT, charging from ~CHG, in packet + BAS notify; `BAT?` for diagnosis | ✅ built, untested (battery issue → check `BAT?`) |
| F3 | Motor: `VIB <ms> [rep] [duty]` (caps, newest wins, auto-off on disconnect), `VIBPIN` (saved in flash, D0–D10), `VIBSCAN` to find the pin, `VIBDUTY` | ✅ built, untested |
| F3b | Pendant-side threshold alert: `CAL` reference + `ALERT <deg> <sec> [ALWAYS]`; LPF gravity (τ 0.5 s), gyro gate 60 dps, 3° hysteresis, 60 s cooldown; default only when **no phone** connected (phone posture engine is primary) | ✅ built, untested |
| F4 | Commands `INFO? BAT? STREAM RATE VIB VIBPIN VIBDUTY VIBSCAN CAL ALERT` over NUS RX **and** USB serial | ✅ built |
| F5 | Power: low-power ODR when idle, slow advertising, wake-on-motion (INT1) + systemOff | ⏳ later (adv fast 30 s then slow done) |
| F7 | 0.2.1 (handoff-doc safety): VIB_PIN_DEFAULT=7, boot safe state (D7 LOW, LEDs off, mic off), autoConnLed off, WDT 8 s, flags bit1 motor / bit2 IMU fault, `INFO? imu=` | ✅ built, needs flash |
| F8 | 0.2.2 (temporary): motor off = high-Z. **0.2.3 reverted to the documented design**: off = D7 driven LOW (boot first), on = HIGH; unused pins released to high-Z. Test pendant 373B motor fault is treated as hardware (user, 2026-12-28) | ✅ 0.2.3 **flashed**, VIBPIN 7 set |
| F9 | Serial: commands end with Enter; message-style senders (one multi-byte burst, no EOL) end after 150 ms silence; per-keystroke terminals need Enter. platformio.ini: `monitor_echo`, `monitor_eol = LF`, `send_on_enter, time` filters, port auto-detected by USB id (a `monitor_port` glob on /dev/serial/by-id does **not** work in pio) | ✅ verified with `pio device monitor` |
| F10 | **0.3.0 posture engine** (posture.cpp): angles vs CAL/CAL FWD, motion gate, hysteresis, grace/repeat/maxrep, pattern buzz, events (RAM ring 64, LOG?/ACK), TIME sync; `CFG` table (16 keys, flash `PST3`, old config ignored → re-set `VIBPIN`/`CAL`); posture packet 0x81 @10 Hz + event 0x82; single TX queue; BLE commands may span writes (idle flush). ALERT/VIBDUTY removed | ✅ flashed 2026-12-28, serial+BLE verified (CFG/CAL/STATE/LOG); slouch → buzz not yet tested on body |
| F12 | Flash event/minute log (QSPI 2 MB), session start/end events | ⏳ |
| F11 | **0.4.0 shared core** (`pendant_core/`, D-029): engine/commands/motor/sensor loop/config moved out of XIAO/src; XIAO keeps setup/main/board.cpp (`lib_deps = symlink://../pendant_core`, `-I include`). New: IMU read failures (25 in a row) → `imuFault` (flags bit2, motor stopped, episode ended), re-init every 5 s; posture packets keep flowing while faulted; VIBSCAN skips pins the board marks busy | ✅ XIAO builds (same size); **XIAO not reflashed yet** (not connected) — flash + `INFO?` → fw=0.4.0, settings kept (`PST3` unchanged) |
| F13 | **ESP32-C6 port 0.4.0** (ESP-IDF 5.5, NimBLE) — see section below | ✅ flashed 2026-12-29 on `SmartHealth-C6-836A`, serial + BLE verified |
| F14 | **0.4.1**: C6 power (auto light sleep 40–160 MHz, BLE modem sleep, MAC/BB power-down; off while USB connected), motor shake ignored by the motion gate, low-battery event/flag, `STATS?` session counters + score | ✅ C6 flashed + verified (BLE replies/stream OK **with light sleep forced on**); XIAO built — **user flashes** |
| F6 | `platformio.ini` in repo with build flags `FW_VERSION`, `NAME_PREFIX`, `VIB_PIN_DEFAULT`; removed unused U8g2/ArduinoJson; vendored `lib/` left as is | ✅ (lib cleanup later, needs testing) |

Files: `src/{main,setup,sensor,comm,vibe,battery,config}.cpp`, `include/*.h`. Settings persist in `/postura.cfg`
(InternalFS, `Config` struct, magic `PST2`). Protocol + command table: `docs/BLE_PROTOCOL.md`.

## Test steps for the user (after flashing)
1. `pio device monitor -b 115200` → type `INFO?`, `BAT?` (battery diagnosis: mV, chg).
2. Find the motor: `VIBSCAN` (serial or `.venv/bin/python -I tools/pendant.py VIBSCAN`), feel which `D<n>` buzzes →
   `VIBPIN <n>` → `VIB 300 2`.
3. Stream check: `.venv/bin/python -I tools/pendant.py` → expect ~25 Hz, ~0 % loss.
4. App: Settings → Scan → `SmartHealth-XIAO-xxxx` → Live data shows format **binary v1**, gyro, battery.
5. Optional: stand straight → `CAL` → `ALERT 20 5 ALWAYS` → lean forward 5 s → buzz. `ALERT 20 10` for offline-only.

## App changes still to do
- `SensorLink.write(RX)` + `SensorController.command()` / `vibrate()`; read replies (ASCII lines on TX).
- Settings: firmware version (`INFO?`), real battery, "Vibrate pendant" toggle + strength + **Test**; dev: VIBPIN/VIBSCAN.
- Alerts (Phase 2 posture engine) send `VIB` when bad posture is held; push `CAL`/`ALERT` config for offline fallback.

## Open
- **Motor wiring fault (2026-12-28, test pendant 373B)**: after the battery was connected the motor ran constantly. IMU noise: D7 driven LOW → 38.6 mg (motor ON), D7 HIGH → 30 mg (still on, weaker), D7 high-Z → 9–12 mg (off/near off). So D7 **sinks** the motor current: the motor's − lead (or the AO3400A drain) is on the D7 net instead of the gate → GPIO overloaded (60–100 mA vs ~15 mA rating). Expected (doc-nrf): BAT+ → motor+ ; motor− → AO3400A **drain**; source → GND; gate ← D7 via resistor, gate pull-down to GND; flyback diode across the motor. Firmware 0.2.2: motor off = **high-Z** (never LOW), boot leaves D7 high-Z, `VIBPIN NONE` saved on this pendant until rewired. (0.2.3 drives D7 LOW again per the doc; keep the battery unplugged until the motor circuit is fixed.)
- **Battery** — now connected: 2845 → 2956 mV while charging (chg=1) = deeply discharged cell in pre-charge; let it charge, re-check `BAT?` (expect >3.3 V, then rising to ~4.2 V).
- (earlier) **Battery not seen**: `BAT?` = 1.86–1.88 V with chg=1, unchanged after ~1 h on USB (2026-12-28) → cell not connected / broken lead / reversed / protection tripped (over-discharged). Motor (D7, AO3400A) did not buzz during VIBSCAN — most likely powered from BAT+, so it needs a working cell. Check with a multimeter: cell voltage on its own leads, then on BAT+/BAT− pads; polarity.
- Optional: 100 mA charging (HICHG LOW) = 0.25 C for 400 mAh — only after checking the cell datasheet (doc says confirm charge current).

## ESP32-C6 (Set 1: XIAO ESP32-C6 + MPU-6050) — `ESP32/`, fw 0.4.0 (2026-12-29)
Build/flash/serial: `cd ESP32 && ~/.platformio/penv/bin/pio run [-t upload]` · `pio device monitor` (USB-JTAG, ttyACM;
**opening the port resets the C6** — normal for its USB-JTAG). Framework **ESP-IDF** (user's project choice) + NimBLE.
Settings: `sdkconfig.defaults` (delete `sdkconfig.seeed_xiao_esp32c6` to regenerate after editing).
| Item | ESP32-C6 implementation |
|---|---|
| Name / DIS | `SmartHealth-C6-<last 2 addr bytes>` (e.g. `SmartHealth-C6-836A`, addr 10:BD:A3:A0:83:6A); DIS Postura / "XIAO ESP32-C6 + MPU-6050" / `xiao-esp32c6` / fw; INFO `hw=xiao-esp32c6` |
| BLE | NUS (same UUIDs) + BAS + DIS, NUS UUID in adv, name in scan response, fast adv 30 s then slow, 15–30 ms conn request, notifications split by MTU (works at BlueZ MTU 23) |
| IMU | MPU-6050 on D4/GPIO22 SDA, D5/GPIO23 SCL (internal pull-ups on as backup), 400 kHz; probes 0x68/0x69, WHO_AM_I 0x68 (also accepts 0x70/0x71/0x73 clones); ±4 g, ±250 dps, DLPF 44 Hz, 50 Hz → 25 Hz averaged (same as XIAO) |
| Motor | D7 / GPIO17 → AO3400A; driven LOW first in `app_main` (+ internal pull-down). **Console moved to USB-JTAG only** — the default UART0 console uses GPIO17 as RX (pull-up → gate could turn on) |
| Board pins | user LED GPIO15 off (HIGH); RF switch GPIO3 LOW + GPIO14 LOW = built-in antenna |
| Settings | NVS blob `postura/cfg` (same `Config` struct/magic as XIAO) |
| Watchdog | task WDT 8 s on the sensor task → panic reboot; brownout detector on |
| Battery | **not measurable**: the XIAO ESP32-C6 has no on-board VBAT divider or charge pin → `BAT? mv=0 pct=-1`, battery byte 255. To add: BAT+ → 200 k → D0 → 200 k → GND, then `BATPIN 0` (saved, no rebuild; `ADC?` shows D0–D2 voltages to find an existing divider) |
| Wi-Fi / 802.15.4 | never started |
Verified 2026-12-29: `INFO? BAT? STATE? CFG? CFG set/validation, CAL (kept after reboot), CAL FWD (rejected flat), BUZZ, VIB, VIBSCAN (D4/D5 skipped), TIME, LOG?`
over USB; over BLE (`tools/pendant.py --name SmartHealth-C6`): same replies, raw v1 + posture packets, 0 % loss.
**Not tested:** motor actually buzzing (wiring on this board unknown to me), slouch on body.
Power (0.4.1): light sleep makes the USB-JTAG port unreliable, so it is blocked while USB is plugged in
(`CONFIG_USJ_NO_AUTO_LS_ON_CONNECTION`). If an upload ever fails with `Errno 71`: hold **BOOT**, tap **RESET**, release BOOT, upload again.
**C6 unit 836A state (2026-12-29):** running a *test* 0.4.1 build that light-sleeps even on USB → its USB port
cannot enumerate (`error -71`), so it can't be flashed by USB until it reboots; the board is packaged (no BOOT/RESET
access). Remote attempts failed: BLE traffic flood + USB port power-cycling (sudo) + CPU flood (the chip still sleeps
between radio events). Works normally over BLE (engine, CFG, buzz). Ways back: (1) next time the case is opened,
BOOT+RESET; (2) unplug USB, let the battery run flat, then plug USB while a watcher puts it in download mode at boot.
**Rule: never flash a build that sleeps on USB to a packaged unit.** F15 (planned): firmware update over BLE (OTA),
so packaged pendants never need buttons.
F16 (proposed, D-036, needs user OK): **off-body state**. A pendant lying on a desk (tilt ≈ 105°) currently reads as
SLOUCH, buzzes up to `maxrep` and makes the score 0. Idea: tilt > 75° for > 10 s or no micro-motion for N min →
state OFF-BODY (excluded like MOVING, no buzz); new state value in the posture packet + `STATS off=`.
Open (C6): battery divider (needed to see battery % at all); ROM boot leaves GPIO17 as UART RX with pull-up for ~0.3 s before `app_main` → the
board's gate pull-down resistor (doc-esp32) must win; deep sleep / power (F5); bonding.
