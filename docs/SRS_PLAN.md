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
| Power: full day on one charge (D-031); session = power on → off | 🟡 | C6 light sleep 0.4.1; low-battery event ≤ 15 %; session counters `STATS?`; runtime test ⏳; wake-on-motion later |

## BLE channels (SRS §3) → mapped onto NUS (D-028)
| SRS channel | Implementation |
|---|---|
| Device status (read/notify): battery, charging, health | posture packet flags + battery byte, BAS, `INFO?`, `BAT?` |
| Real-time stream (notify): pitch/roll | posture packet 0x81 (10 Hz default), raw v1 for debug |
| Configuration writes | `CFG k=v`, `CAL`, `CAL FWD`, `SNOOZE`, `ACK`, `TIME` |
| Offline data sync (read/ack) | `LOG?` → event packets 0x82, `LOG ACK <id>` |
A dedicated GATT service with 4 characteristics is possible later; not needed for function (one notify stream,
packet type by length + first byte).

## App (user) — Phase 3 done 2026-12-29 with the XIAO (details + interpretations: HISTORY.md, D-032…D-035)
| SRS item | Status | Next |
|---|---|---|
| Login / user, persona (age, sex, job) | ✅ | auth ✅; Settings → Profile (birth year, sex, occupation) → `profiles` (no migration), privacy notice v2026-12-29 |
| Mobile **APK** | ⏳ | Android build route (Phase 7); iPhone via Codemagic |
| Device / battery status | ✅ | Settings card, alerts page |
| Calibration (manual or preset), from hardware/app | ✅ manual | wizard ✅, dashboard "Set neutral now" when not calibrated; "preset by system"/AI auto-calibration ⏳ (needs recordings) |
| Current posture status | ✅ | Dashboard ring from the pendant state + ° from neutral |
| Warning feedback mode (dismiss in app or automatic when corrected) | ✅ | Dashboard Dismiss (`ACK`) / Snooze 30 min / Resume; auto on correction (pendant). Notification actions ⏳ Phase 5 |
| Posture score (time in alignment vs slouching, D-030) | ✅ | daily score ring (goal 90), session score; from pendant `STATS?` counters |
| Statistics, slouch count, trends d/w/m | ✅ | Trends Day/Week/Month bars, spikes, average vs previous period |
| Smart warning (times you usually slouch) | ✅ (in-app) | dashboard heads-up at usual slouch hours (D-033); phone notification ⏳ Phase 5 |
| Session rating, reflection notes | ✅ | session 1–5 stars + name; daily reflection chips + Other + note |
| AI advice / coach | ✅ rule-based | rules in HISTORY.md; LLM later (needs paid API → not this phase) |
| Data history storage, export CSV/Excel | ✅ | local Drift DB; CSV export (hourly/sessions/events/reflections) |

## Admin / analytics (SRS §5)
Session duration, battery per session, warnings per session (duration/intensity), user reaction (corrected /
button / app ack), persona → staff dashboard (D-021 pending) + export. Data source = pendant events (END has
reaction time + dismissed flag, battery %) → daily_summaries/events jsonb (D-012) → cloud. ⏳ Phase 3–4.

## What is required (blocking / inputs)
1. **Hardware**: working motor circuit (AO3400A wiring) + battery connection — user (in progress).
2. **Real-wear recordings** to tune thresholds/presets and the free-hang problem: upright, slouch, lean, walk,
   stand↔sit, desk work (Live data → CSV) — user + Claude.
3. 🟡 Posture score: SRS §4 says "time spent in target alignment vs. slouching" → **D-030**: score = % of tracked time upright (GOOD = 1, WARNING = ½, SLOUCH = 0; moving / not calibrated not counted), goal 90 %. Pendant already counts it (`STATS?`). User may still refine the "90th percentile" wording.
4. ✅ **No physical button** (user, 2026-12-29). User reaction to a warning = *corrected posture* (END event, reaction s) or *dismissed in the app* (ACK, `dismissed` flag). "กดปุ่ม" in the SRS maps to the app's Dismiss button.
5. ✅ **Battery target = a full day of wear on one charge** (user, 2026-12-29; D-031). C6: light sleep + BLE sleep (fw 0.4.1). Needs a real runtime test on battery.
6. Android phone for APK testing (Phase 7).

## Order of work (proposed)
1. ✅ Thresholds/engine on pendant + settings page (this step).
2. Hardware fixes → test alerts on body; record CSVs; tune presets.
3. ✅ App event store (Drift) → dashboard/trends/coach real data, dismiss/snooze, score, statistics, export,
   persona (2026-12-29). ⏳ F12 flash log (minute summaries), F16 off-body state.
4. Notifications (Phase 5): alert/smart-warning notifications with Dismiss/Snooze actions; background BLE.
5. Admin dashboard (D-021) + cloud sync of summaries/sessions (Phase 4).
6. Power (F5) + battery benchmark; Android APK; iPhone build.
