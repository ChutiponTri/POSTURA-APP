# Progress

## Phase checklist
### Phase 0 — scaffold ✅
- [x] Flutter project in `POSTURA/` (android, ios, linux)
- [x] FlexColorScheme light/dark theme + `PostureColors` extension, theme mode persisted
- [x] Responsive shell (bottom nav / rail), 4 tabs with demo data styled after `refimg/`
- [x] Widget tests: tabs, sign-in, consent, settings+orgs × phone/iPad × orientations × themes — 30 passing
- [x] Linux window 430×900, title "Postura"
- [x] Docs: CLAUDE.md, PLAN, DECISIONS, CLOUD_SYNC, BLE_PROTOCOL, PROGRESS
- [ ] **User action:** install Linux build deps: `sudo apt update && sudo apt install clang cmake ninja-build libgtk-3-dev lld-18` then `cd postura && flutter run -d linux`

### Phase 1 — BLE
- [x] universal_ble (D-023); scan by name prefix `SmartHealth` OR NUS UUID; Android/iOS permissions added
- [x] Connect, subscribe TX; SensorParser: legacy ASCII (regex over stream, handles lost/merged pieces, AZ rebuilt) + binary v1 (seq gaps, battery, charging); auto-detect per packet
- [x] Connection state → app bar CONNECTED chip & Settings SensorCard (status, Hz, format, battery, scan sheet, disconnect)
- [x] Auto-reconnect with back-off 1–30 s, remember last device (`sensor.last_id`), pause on Bluetooth off
- [x] Live data screen `/settings/sensor`: values, |a|, tilt, 30 s chart, rate/loss stats, raw packets, CSV recording (samples + raw)
- [x] Tests: parser replays 3 real captures (113/164/166 readings = Python tool), controller fake-link test, live screen 4 sizes × 2 themes — 50/50 pass, analyze clean
- [ ] **Run on Linux against the real nRF52840** (blocked: user must install Linux build deps, see Phase 0)
- [ ] Test on iPhone (Phase 6 build route) — iOS MTU/interval may raise the rate
- [ ] ESP32-C6 capture + test (not yet sniffed)
- [x] XIAO firmware 0.2.0 (user's own code, D-025): binary v1 25 Hz + seq + gyro, ±4 g/±245 dps, battery, real DIS/name `SmartHealth-XIAO-<mac4>`, ASCII commands (INFO?/BAT?/VIB/VIBPIN/VIBSCAN/CAL/ALERT…), pendant-side offline alert — **builds clean, not flashed yet**
- [ ] **User action:** flash XIAO (`cd XIAO && ~/.platformio/penv/bin/pio run -t upload`), then `VIBSCAN` to find motor pin → `VIBPIN <n>`, and `BAT?` for the battery problem (FIRMWARE_PLAN "Test steps")
- [x] App: `SensorLink.write`, command/reply, handshake (TIME/INFO?/CFG?), Settings → Posture alerts page (presets, thresholds, vibration + Test), Calibrate button (2026-12-28)
- [x] Firmware 0.3.0 pendant posture engine + CFG (D-027, docs/POSTURE_ALERTS.md)
- [ ] **User test on body**: Settings → Posture alerts → Set neutral → slouch > 20° for 10 s → buzz + live "Buzz in" countdown (needs motor fix)
- [ ] F12 flash log + app event store; Dismiss/Snooze buttons in app; firmware version + battery in Sensor card

### Phase 2 — posture engine (firmware assumed OK for now, D-007; AZ truncation may limit accuracy)
### Phase 3 — Drift DB + real data in screens
### Phase 4 — auth + cloud sync (design decided; partly done early)
- [x] Supabase chosen; `env.json` (gitignored) + `env.example.json`; `.vscode/launch.json` passes `--dart-define-from-file=env.json`
- [x] Supabase init in `main.dart` (PKCE); local-only mode when env.json absent
- [x] AuthController: online / offline (remembered user) / signedOut / localOnly; router redirect to `/sign-in`
- [x] Sign-in screen: sign in, sign up + 6-digit confirm code, forgot password via code; responsive; tested
- [x] Settings → Account card (status, sign out with confirm)
- [x] SQL migration + RLS (orgs/memberships, staff read-only) — tested on local Postgres (`tools/test_migration.py`)
- [x] Migration 1 applied on Supabase (2026-12-25, verified via REST)
- [x] Migration 2: org join codes + admin invites (pending → accept) + consent-gated staff access + member/role RPCs — tested locally (30+ checks)
- [x] Privacy notice + consent screen (router: sign-in → consent → app); consent upserted to `profiles` (creates profile row), retried when back online
- [x] Settings → Class / Organization card: join with code (with share consent), accept/decline invites, leave, create org (shows join code); cached for offline
- [ ] **User action:** run migration 2 in SQL editor; turn off "Confirm email" for dev (templates locked without custom SMTP)
- [ ] Before real users: free custom SMTP (Brevo/Resend) → add `{{ .Token }}` to Confirm signup + Reset password templates
- [ ] Staff dashboard (`/staff`, pending D-021)
- [ ] Account deletion flow (D-022)
- [ ] Drift outbox + SyncService (batched upserts, delta pulls, triggers per CLOUD_SYNC.md) — needs Phase 3 DB
- [ ] Per-user local DB file (D-019)
### Phase 5 — notifications + background BLE
### Phase 6 — iPhone build/sideload · Phase 7 — Android device test

## Known issues
- Old company firmware (`SmartHealth-nRF52840`) truncates each line at 23 bytes (AZ lost), ~3.7 Hz, no gyro — fixed by reflashing with XIAO 0.2.0 (binary v1).
- Linux build deps missing on dev machine (clang, cmake, ninja, GTK3 dev) — `flutter run -d linux` not yet tried.
- Email confirmation is ON in Supabase; templates need `{{ .Token }}` for the in-app code flow.

## Session log
- **2026-12-24** — Chose Flutter; sniffed nRF52840 over BlueZ (found truncation bug); created project, theme, responsive shell, 4 demo screens, layout tests (8/8 pass, analyze clean); wrote plan + cloud sync proposal. Next: user installs Linux deps & answers D-007/D-008/D-010…D-013/D-016; then Phase 1 BLE.
- **2026-12-24 (2)** — Decisions: Supabase, online-first-then-offline auth, multi-device/day, events packed in daily rows, staff (teacher/coach/admin) read access, firmware treated as company-custom/assumed OK. Installed Supabase agent skills (.claude/skills). Wrote + locally tested migration/RLS; added Supabase init, auth controller, sign-in flow, account card; 16/16 widget tests pass, analyze clean. Verified project reachable; migration not applied yet. Next: user applies SQL + email templates + installs Linux deps → Phase 1 BLE on Linux, then Phase 3 Drift + outbox.
- **2026-12-25** — User applied migration 1 (verified). Decided D-017 (consent wording, draft) and D-020 (join code + admin invite). Wrote migration 2 (codes, invites, consent-gated staff access, RPCs) + rewrote RLS tests (pass; verified a broken expectation fails). Added privacy notice/consent screen + router gate, consent→profiles upsert, Settings org card. 30/30 tests, analyze clean. Proposed D-021 (staff dashboard inside this project, web/desktop). Next: user runs migration 2 + email templates + Linux deps; answer D-021; then Phase 1 BLE.
- **2026-12-25 (2)** — Re-captured nRF52840 30 s (static): steady 90 ms/packet, no FIFO bursts, ~3.7 readings/s, 23-char truncation, ~12 % dropped pieces; parser strategy (regex over stream, AZ from sign + magnitude reconstruction) documented in BLE_PROTOCOL.md. Added tools/ble_capture.py. Next: motion test + connection-interval test + ESP32-C6.
- **2026-12-25 (3)** — Motion test attempt (45 s): same 3.66 Hz pacing; found AZ can be dropped entirely (no sign) when AX/AY are negative; motion barely visible (≤0.07 g) → either not moved much or firmware smooths heavily. Repeat with 90° flip + hard shake pending.
- **2026-12-25 (4)** — Repeat motion test: gravity moved fully to X (+0.99 g) → orientation follows; no shake spikes (max step 0.23 g, |a| ≤ 1.04 g) → firmware likely smooths output. Motion gate to use tilt-rate/variance, not |a| spikes. See BLE_PROTOCOL.md.
- **2026-12-26** — Phase 1 BLE built: chose universal_ble over flutter_blue_plus (licence, D-023). Added `lib/features/sensor/` (parser, link seam, controller with auto-reconnect/remember, Settings card + scan sheet, live data screen with chart + CSV). Real captures copied to `test/fixtures/` as parser regression tests. 50/50 tests, analyze clean. Not yet run on hardware from the app: Linux build deps still missing. Next: user runs `sudo apt update && sudo apt install clang cmake ninja-build libgtk-3-dev lld-18`, then `flutter run -d linux --dart-define-from-file=env.json` → Settings → Scan → Live data; then Phase 2 posture engine.
- **2026-12-26 (2)** — Restructured repo: Flutter app moved to `postura/` (git mv, history kept); root keeps docs/, supabase/, tools/, recordings/, refimg/, blechar/, CLAUDE.md, .vscode (cwd=postura). Room for `hardwareESP32/` and `hardwarenrf/` firmware folders (user adds). Root README + .gitignore added. 50/50 tests, analyze clean from postura/.
- **2026-12-26 (3)** — User got Linux build working (needed `lld-18` besides clang/cmake/ninja/gtk). Sign-up confirm: built-in mailer sends a **link only** (template locked without SMTP) → confirm step now = click link, then Continue (signs in with the kept password); code field optional for later SMTP; Resend email; sign-in with unconfirmed email jumps to confirm step; friendly messages for common Supabase error codes.
- **2026-12-27** — SMTP: Resend on own domain chosen (D-024), domain verified, manual SMTP set; no email seen in Resend yet (debug steps given). Reviewed `XIAO/` firmware (XIAO nRF52840 Sense, LSM6DS3 accel+gyro, JSON over NUS ~10 Hz, no vibration code, DEVICE_NAME undefined, race on globals) → wrote **docs/FIRMWARE_PLAN.md** (plan only, awaiting answers Q1–Q5; vibration hardware model unknown).
- **2026-12-28** — User answered Q1–Q5: XIAO code is their own (company code incomplete → D-025, D-007 superseded), part is a **vibration motor** (pin unknown, battery fitted but misbehaving), keep `SmartHealth` prefix, ESP32-C6 later with same protocol. Implemented XIAO firmware 0.2.0 (F1–F4, F6; F5 power later): struct queue + seq, IMU ±4 g/±245 dps ODR 52 Hz → binary v1 25 Hz, VBAT/charging battery, DIS, commands over BLE RX + USB serial, motor via runtime `VIBPIN` + `VIBSCAN`, `CAL`/`ALERT` offline fallback (D-026); platformio.ini with build flags. Builds warning-free (`pio run`), **not flashed/tested on hardware**. Added `tools/pendant.py` (commands + stream rate/loss). Docs: FIRMWARE_PLAN status table + test steps, BLE_PROTOCOL v1 + command table. Next: user flashes + VIBSCAN + BAT?, then app-side write/vibrate + Phase 2 posture engine.
- **2026-12-28 (2)** — User flashed 0.2.0: advertises `SmartHealth-XIAO-373B` (D5:58:62:EE:37:3B). Over BLE (`tools/pendant.py`): INFO?/BAT?/VIBPIN? reply OK, binary v1 at 25 Hz (seq +25/s), 0 loss, MTU 23. **Battery: `BAT mv=1875 chg=1`** → VBAT ≈1.9 V = battery not connected / bad solder / over-discharged (protection cut); needs multimeter check on BAT+/BAT− pads. USB serial gave no replies (VS Code Serial Monitor sends without newline) → firmware now ends a serial command after 100 ms silence (rebuilt, needs reflash). VIBSCAN result still pending. `.venv` was missing → recreated (bleak).
- **2026-12-28 (3)** — VIBSCAN over BLE ran OK (D0..D10) twice. Recorded at 50 Hz: no pin produced a clear vibration signature (pulse std ≤ 7 mg / 2.7 dps vs baseline ≤ 3 mg / 0.5 dps; D5/D6 slightly up — inconclusive; a running coin motor should give tens of mg). Hypothesis: motor supply comes from BAT+ (battery reads 1.9 V = absent/dead) so it cannot spin on USB alone; or motor is on a non-header pin. Waiting for user: did anything buzz, battery multimeter check, motor wiring (supply + which pin the transistor base goes to).
- **2026-12-28 (4)** — User added company handoff PDFs `docs/doc-nrf.pdf` + `docs/doc-esp32.pdf`: **motor = D7 (P1.12 nRF / GPIO17 C6) → AO3400A**, battery Li-Po 400 mAh 402530, BQ25101, LEDs active-low, mic off, ESP32-C6 uses external MPU-6050 (D4/D5, 0x68). Set `VIBPIN 7` on the pendant (saved) + `VIB 500 2` sent (result unknown). Battery still 1.86 V after ~1 h on USB → cell not seen (wiring/protection), likely why the motor can't run. Firmware 0.2.1 built (not flashed): default motor D7, boot safe state, LEDs/autoConnLed off, mic off, 8 s watchdog, flags bit1 motor / bit2 IMU fault. Charging: any USB-A port is enough (BQ25101 50 mA default).
- **2026-12-28 (5)** — 0.2.1 is flashed (INFO? fw=0.2.1 vibpin=D7 imu=ok). After upload the board re-enumerated as **/dev/ttyACM1** (ACM0 was held by VS Code) — serial commands work there without newline. BAT? now 960 mV (was 1.86 V) → floating reading = battery effectively not connected. Hardware TODO for user: multimeter battery check / rewire, then VIB test, then pendant.py stream + app test.
- **2026-12-28 (6)** — Battery connected by user → motor ran constantly. Measured (IMU noise): D7 LOW = motor on, D7 high-Z = off → motor/drain wired to D7 instead of the AO3400A gate (GPIO sinking motor current). Set `VIBPIN NONE` (saved), built + **flashed 0.2.2** (motor off = high-Z everywhere). After flash: INFO fw=0.2.2 vibpin=NONE, noise 12 mg (user to confirm motor stopped). Battery 2845→2956 mV charging (deep-discharged, pre-charge). User TODO: confirm motor stopped, check motor wiring vs doc-nrf (motor− → drain, gate ← D7), let battery charge.
- **2026-12-28 (7)** — Motor still vibrates with 0.2.2 + VIBPIN NONE (D7 high-Z, firmware drives no header pin) → not firmware-controlled; hardware fault (AO3400A shorted / D-S swapped / gate floating without pull-down / motor wired straight to BAT+ and GND). Told user to unplug the battery and test: USB-only, bootloader mode (double-tap reset = firmware not running), multimeter on MOSFET + motor leads.
- **2026-12-28 (8)** — User: treat motor as hardware trouble, keep code "as it should be". Flashed **0.2.3**: motor off = D7 LOW (doc design), `VIBPIN 7` restored. Serial fixed/verified: `pio device monitor` (auto port, echo, LF, send_on_enter) → INFO?/BAT? reply; idle-flush only for burst senders. Battery charging: **3395 mV** (pct 2, chg=1). Serial gotchas: only one program may hold the port; close the monitor before upload; port may renumber ttyACM0↔1.
- **2026-12-28 (9)** — Read `Postura SRS.docx` → **docs/SRS_PLAN.md** (requirements → status, BLE channel mapping, work order, open inputs). SRS "edge autonomy" → **D-027** (pendant runs the engine; supersedes D-026), **D-028** (SRS BLE channels as logical channels on NUS). Designed thresholds → **docs/POSTURE_ALERTS.md** (16 CFG keys, presets Gentle/Standard/Strict, state machine, events). Firmware **0.3.0** flashed: posture.cpp engine, CFG/CAL FWD/ACK/SNOOZE/TIME/LOG/BUZZ/STATE, posture packet 0x81 + event 0x82, config `PST3` (VIBPIN re-set to D7 by default). Verified over serial + BLE (CFG validation, CAL, STATE, packets); slouch→buzz on body not tested (motor hardware fault, can't tilt remotely). App: pendant_protocol.dart, SensorLink.write, controller command/handshake/applyConfig/calibrate/testBuzz, **Settings → Posture alerts** page, Settings calibrate button live. Tests 68/68, analyze clean. Next: user tests on body (CAL → slouch → buzz/events), hardware fixes, then F12 flash log + Phase 3 DB.
