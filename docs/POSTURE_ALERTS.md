# Posture alerts — threshold design (pendant-side engine, app-tunable)

Source of requirements: `Postura SRS.docx` §2 "Edge autonomy" (angle, grace timer, vibration run on the MCU and
work without the phone) and §3 "Configuration writes" (baseline, thresholds, grace periods, vibration patterns
written to pendant memory). Decision: **D-027**. Implemented in firmware **0.3.0** (`pendant_core/src/posture.cpp`, shared by the XIAO nRF52840 and the ESP32-C6 since 0.4.0) and the
app (`lib/features/sensor/data/pendant_protocol.dart`, `lib/features/settings/alert_settings_screen.dart`).

## Pipeline (every IMU sample, 25 Hz)
1. **Gravity low-pass**: `g += k·(a − g)`, `k = dt/(tau + dt)` → removes pendant swing (cord swing ≈ 0.7–1 Hz).
2. **Angles vs calibration**
   - `CAL` stores neutral `n` (unit gravity while sitting/standing straight).
   - `CAL FWD` (optional) stores a forward-lean sample → forward axis `f = ⟂(fwd, n)`, side axis `s = n × f`.
   - `tilt = acos(g·n)`; with FWD: `pitch = atan2(g·f, g·n)` (+ = forward), `roll = atan2(g·s, g·n)`.
     Without FWD: pitch = tilt (unsigned), roll = 0, side check off.
3. **Motion gate**: |gyro| > `motion` °/s → MOVING; stays MOVING until still for `still` s. MOVING pauses the timer
   (doesn't reset it) so walking/bending/swinging never triggers a buzz. The pendant's **own motor** is ignored
   (gyro not checked while it buzzes + 200 ms), otherwise every buzz would count as movement (found on the C6, 0.4.1).
4. **Level with hysteresis**: GOOD → WARN when pitch > `warn`; → SLOUCH when pitch > `slouch` (or |roll| > `side`
   if side ≠ 0). Leaving a level needs `hyst` ° below its limit.
5. **Episode** = continuous SLOUCH. Timer `held` counts only while not moving.
   - First buzz when `held ≥ grace`; then every `repeat` s of further slouch, at most `maxrep` buzzes per episode.
   - Ends automatically when posture is corrected (level < SLOUCH) → `END` event with reaction time.
   - Phone `ACK` = user dismissed (no more buzzes this episode) · `SNOOZE <min>` = no buzzes for a while.
6. **Buzz** = pattern `pulses` × `on` ms, `off` ms apart, strength `pwr` % (soft PWM). Hard caps in vibe.cpp
   (≤ 2 s per pulse, ≤ 5 pulses, newest command wins, off on disconnect, 8 s watchdog).

States sent to the app: `NOCAL`, `GOOD`, `WARN`, `SLOUCH`, `MOVING`.

## Parameters (`CFG key=value …`, saved in flash; `CFG?` reads, `CFG HELP` lists, `CFG RESET`)
| key | range | default | meaning |
|---|---|---|---|
| en | 0–1 | 1 | vibration alerts on (tracking continues when off) |
| warn | 3–60 ° | 10 | WARNING (no buzz) — must be < slouch |
| slouch | 5–90 ° | 20 | SLOUCH, grace timer runs |
| side | 0–90 ° | 0 | side lean counts as slouch (0 = off, needs CAL FWD) |
| hyst | 1–10 ° | 3 | hysteresis |
| grace | 1–600 s | 10 | slouch held before the first buzz |
| motion | 10–500 °/s | 60 | gyro magnitude = moving |
| still | 0–30 s | 2 | stillness needed after motion |
| repeat | 0–600 s | 30 | reminder interval, 0 = once |
| maxrep | 1–20 | 3 | buzzes per episode |
| pulses | 1–5 | 2 | pattern pulses |
| on | 50–2000 ms | 300 | pulse length |
| off | 50–2000 ms | 200 | pause between pulses |
| pwr | 10–100 % | 100 | strength |
| tau | 100–5000 ms | 500 | angle smoothing |
| rate | 0–25 Hz | 10 | posture packets to the phone (0 = off) |

Writes are **all-or-nothing** per command (bad key / out of range / warn ≥ slouch → `ERR …`, nothing changes).
The app validates the same rules first, sends only changed keys (≤ 6 per line; warn+slouch always together).
**Single source of truth**: `cfgDefs[]` in `posture.cpp`; `PendantCfg.params` in the app mirrors it — change both.

## Presets (app)
| preset | warn | slouch | grace | repeat | maxrep | pulses × on | pwr |
|---|---|---|---|---|---|---|---|
| Gentle | 15° | 30° | 30 s | 60 s | 2 | 1 × 300 ms | 60 % |
| **Standard** (= firmware defaults) | 10° | 20° | 10 s | 30 s | 3 | 2 × 300 ms | 100 % |
| Strict | 7° | 15° | 5 s | 20 s | 5 | 2 × 400 ms | 100 % |
Any other combination shows as "Custom". Advanced keys (hyst, motion, still, tau, off, rate) are not part of presets.

## Settings page (app) — Settings → Posture alerts → `/settings/alerts`
Live status (state, angle, "buzz in", buzzes) · calibration (Set neutral / Set forward) · alerts on/off · preset
segmented button · sliders (warn, slouch, grace, repeat, maxrep, side) · vibration pattern (pulses, length,
strength) + **Test vibration** (`BUZZ`, plays the saved pattern) · Advanced (hyst, motion, still, tau, off, rate,
reset to defaults) · **Save to pendant** (edits stay local until saved; Discard). Read-only with defaults when no
pendant / old firmware. Settings main page: "Calibrate Neutral Posture" now sends `CAL`; the alerts card shows a
summary + preset chip.

## Events (for history / admin analytics, SRS §5)
`ALERT` (buzz #n, held s, peak) · `END` (alerts, duration, peak, reaction s first buzz → corrected, dismissed flag) ·
`ACK` · `SNOOZE`. Time = unix s after the app's `TIME` on connect, else uptime s (flag). Stored in a 64-entry RAM
ring on the pendant: `LOG?` replays, `LOG ACK <id>` drops. Flash log (survives power-off) = next step (F12).

## Session counters + score (fw 0.4.1, D-030)
`STATS?` → seconds in each state since power-on, episodes, buzzes, app dismissals, battery at start/now and
`score` = 100 × (GOOD + ½ WARNING) / (GOOD + WARNING + SLOUCH); goal 90. Low battery (≤ 15 %, not charging) →
event `LOWBAT` once + flag bit7 (no buzz, so it is never confused with a posture alert).

## Known limits / to tune with real wear
- **Free-hanging pendant**: when the user leans far forward the pendant can swing off the chest and hang plumb
  ≈ looks upright. Mitigations: SRS form factor (collar/short cord), `tau`, later a swing detector (pendulum
  oscillation at ~0.8 Hz while tilt ≈ 0) → treat as slouch. Needs CSV recordings of real wear.
- Thresholds are angles of the **chest at the pendant**, not spine angles; presets are starting points, tune on users.
- Smart warning (SRS "warn at times you usually slouch") = app heads-up banner at usual slouch hours (D-033, HISTORY.md); adjusting `CFG` by time of day / notifications = Phase 5.
- **Pendant off the body** (desk, bag) currently classifies as SLOUCH and buzzes → off-body state proposed (D-036 / F16).
