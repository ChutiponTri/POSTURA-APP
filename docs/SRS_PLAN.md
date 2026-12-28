# SRS → plan (from `Postura SRS.docx`, reviewed 2026-12-28)

Legend: ✅ done · 🟡 partial · ⏳ planned · ❓ needs input

## Hardware (pendant)
| SRS item | Status | Notes / next |
|---|---|---|
| 6-axis IMU, pitch/roll, motion filter (walking, bending) | ✅ fw 0.3.0 | gyro gate + still time; swing detector later (POSTURE_ALERTS "Known limits") |
| Edge autonomy: angle, grace timer, vibration on MCU, works without phone | ✅ fw 0.3.0 | D-027 |
| Haptic: customizable intensity, duration, pulse pattern | ✅ | `pulses/on/off/pwr`; **motor circuit faulty on test pendant** (hardware) |
| BLE sync + parameter updates | ✅ | NUS + `CFG` |
| Battery % real time, charging | 🟡 | measured; **battery wiring/cell to fix**; runtime test ≥ 1 day / > 3 h wear ❓ |
| Onboard storage: offline posture log | 🟡 | RAM ring 64 events + LOG?/ACK; ⏳ F12 flash log (2 MB QSPI on board) incl. minute summaries |
| Feedback status: vibration processed on device, timestamp sent to app | ✅ | events + `TIME` sync |
| Form factor: size, weight, colour, material, 3D cover, minimal swing | ❓ | mechanical — not in software scope |
| Power: session = power on → off | ⏳ | F5 sleep/wake-on-motion; session start/end events |

## BLE channels (SRS §3) → mapped onto NUS (D-028)
| SRS channel | Implementation |
|---|---|
| Device status (read/notify): battery, charging, health | posture packet flags + battery byte, BAS, `INFO?`, `BAT?` |
| Real-time stream (notify): pitch/roll | posture packet 0x81 (10 Hz default), raw v1 for debug |
| Configuration writes | `CFG k=v`, `CAL`, `CAL FWD`, `SNOOZE`, `ACK`, `TIME` |
| Offline data sync (read/ack) | `LOG?` → event packets 0x82, `LOG ACK <id>` |
A dedicated GATT service with 4 characteristics is possible later; not needed for function (one notify stream,
packet type by length + first byte).

## App (user)
| SRS item | Status | Next |
|---|---|---|
| Login / user, persona (age, sex, job) | 🟡 | auth ✅; persona fields in profile ⏳ (migration + consent text) |
| Mobile **APK** | ⏳ | Android build route (Phase 7); iPhone via Codemagic |
| Device / battery status | ✅ | Settings card, alerts page |
| Calibration (manual or preset), from hardware/app | ✅ manual | wizard ✅; "preset by system"/AI auto-calibration ⏳ (needs recordings) |
| Current posture status | ✅ (alerts page) | Dashboard ring from pendant state ⏳ Phase 2/3 |
| Warning feedback mode (dismiss in app or automatic when corrected) | ✅ fw | app Dismiss/Snooze buttons + notification actions ⏳ |
| Posture score (90th percentile of goal range …, time in alignment) | ⏳ | define formula (❓ exact SRS meaning), from events + minute buckets |
| Statistics, slouch count, trends d/w/m | ⏳ | Phase 3 Drift DB from events |
| Smart warning (times you usually slouch) | ⏳ | app adjusts CFG by schedule |
| Session rating, reflection notes | 🟡 | UI exists (demo); store in DB Phase 3 |
| AI advice / coach | ⏳ | rule-based first (no paid API, D-?), later LLM |
| Data history storage, export CSV/Excel | 🟡 | CSV raw recorder ✅; summary export ⏳ |

## Admin / analytics (SRS §5)
Session duration, battery per session, warnings per session (duration/intensity), user reaction (corrected /
button / app ack), persona → staff dashboard (D-021 pending) + export. Data source = pendant events (END has
reaction time + dismissed flag, battery %) → daily_summaries/events jsonb (D-012) → cloud. ⏳ Phase 3–4.

## What is required (blocking / inputs)
1. **Hardware**: working motor circuit (AO3400A wiring) + battery connection — user (in progress).
2. **Real-wear recordings** to tune thresholds/presets and the free-hang problem: upright, slouch, lean, walk,
   stand↔sit, desk work (Live data → CSV) — user + Claude.
3. ❓ Posture score formula ("90th percentile of goal range to minimum goal by times") — confirm meaning.
4. ❓ Is there a **physical button** on the pendant ("กดปุ่ม" in user reaction)? None in doc-nrf; reset only.
5. ❓ Battery target: "1 day use > 3 hours" = ≥ 3 h continuous wear per day? → sets F5 power work.
6. Android phone for APK testing (Phase 7).

## Order of work (proposed)
1. ✅ Thresholds/engine on pendant + settings page (this step).
2. Hardware fixes → test alerts on body; record CSVs; tune presets.
3. F12 flash log + session events; app event store (Drift) → dashboard/trends real data (Phase 3).
4. Notifications + dismiss/snooze from the phone; smart warning schedule.
5. Score + statistics + export; persona; admin dashboard (D-021) + sync (Phase 4).
6. Power (F5) + battery benchmark; Android APK; iPhone build.
