# Postura — implementation plan

## Testing strategy (decided)
| Target | How | When |
|---|---|---|
| **Linux desktop** | `flutter run -d linux`, laptop BT → real sensors, hot reload | daily (main loop) |
| Layout | `flutter test` renders every tab at iPhone/iPad × portrait/landscape × light/dark | every change |
| iPhone | No Mac: Codemagic free tier unsigned IPA + sideload with free Apple ID (AltServer-Linux/SideStore, 7-day expiry). With a Mac: Xcode + free Apple ID → `flutter run` over USB | milestone checks |
| Android | Real phone over USB (emulator can't reach real BLE) | when a phone is available |

## Architecture
```
BLE (universal_ble, D-023) ─► FrameParser (ASCII legacy | binary v1) ─► ImuSample stream (25–50 Hz)
   ─► PostureEngine (filters, swing/motion gating, classifier, hysteresis + warning delay)
        ├─► live state  → Riverpod → Dashboard ring  (in-memory only)
        ├─► alerts      → flutter_local_notifications
        └─► aggregates  → Drift (local SQLite) = single source of truth for UI
                              └─► SyncService (outbox, batched upserts) ─► Cloud (see CLOUD_SYNC.md)
Auth (cloud provider) ─► gates sync only; app works offline after first sign-in
```
Folders (feature-first): `lib/core/{theme,layout,widgets,db,ble}`, `lib/features/<feature>/{data,domain,ui}`.

## Posture engine (necklace-aware)
**Since 2026-12-28 (D-027) the alerting engine runs on the pendant** — see docs/POSTURE_ALERTS.md. The steps below remain the design for app-side analysis (score, swing detector research, CSV tuning).
1. Gravity vector from accel; complementary filter with gyro (α≈0.98) once gyro data exists.
2. **Angle = angle between current gravity vector and calibrated neutral vector** (robust to pendant twist), plus signed forward/back component.
3. Low-pass ~0.3 Hz to remove pendulum swing (cord ~30–50 cm → swing ≈0.7–1 Hz).
4. **Motion gate**: high gyro magnitude or accel variance → `MOVING` (no alerts, excluded from score).
5. **Free-hang detector**: orientation ≈ plumb + oscillation at pendulum frequency → likely leaning forward → counts as SLOUCH.
6. States: GOOD <10°, WARNING 10–20°, SLOUCH >20° (tunable); hysteresis ±2°; alert after warning delay (3/5/10 s).
7. Tune with CSV recordings (upright, slouch, lean-to-type, walk, stand/sit) from the Linux debug screen.

## Local DB (Drift / SQLite) — decided
**Built 2026-12-29 (D-032):** `hour_buckets`, `pendant_events`, `sessions`, `reflections` in `postura/lib/features/history/data/history_db.dart` (see HISTORY.md). Below = full target incl. sync columns (Phase 4).
Tables (all rows carry `updated_at`, `sync_state` where synced):
- `devices` (id, ble_id, name, model, fw, last_seen)
- `calibrations` (id, device_id, gx, gy, gz neutral vector, created_at)
- `posture_events` (id uuid, start, end, state, peak_deg, mean_deg) — state *changes* only, not samples
- `minute_buckets` (minute, good_s, warn_s, slouch_s, moving_s, mean_deg) — local only, retention 90 days
- `sessions` (id uuid, start, end, label, score, stats json)
- `daily_summaries` (day, score, totals, slouch_count, hourly json[24])
- `reflections` (day, factors, note)
- `settings` (key, value) · `sync_meta` (table, last_pushed_at, last_pulled_at)
Raw samples are never stored except explicit CSV recordings in `recordings/` (gitignored).

## UI (from refimg/, adapted)
- Dashboard: live ring (GOOD/WARNING/SLOUCH/**MOVING**/NO DEVICE), daily score ring + weekly avg, slouch count, aligned time, coach insight. Landscape/iPad: ring left, cards right.
- Trends: Day/Week/Month, hourly bars with spike highlight, weekly avg, most frequent factor, session log.
- Coach: rule-based (no AI/paid API now) daily summary, exercise + ergonomic tip cards, daily reflection chips.
- Settings: device scan/picker, battery/firmware, calibrate (`CAL`), **Posture alerts page** `/settings/alerts` (presets, thresholds, grace, reminders, vibration pattern + test, advanced), appearance (System/Light/Dark), account.
- Debug (dev builds): raw values, filtered angle, state, packet rate/drops, record CSV.
- Auth screens: sign in / sign up / forgot password; "Continue offline" (pending D-010).

## Phases
0. Scaffold, theme, responsive shell, docs ✅
1. BLE: scan, connect, NUS notify, legacy+v1 parser, auto-reconnect, debug screen
2. Posture engine on the pendant + calibration + settings page ✅ (fw 0.3.0); CSV recording/tuning on real wear ⏳
3. Drift DB, aggregates, real data in Dashboard/Trends/Coach ✅ (2026-12-29, docs/HISTORY.md — data = pendant `STATS?` counters + events, D-032)
4. Auth + cloud sync (after cloud decisions in DECISIONS.md)
5. Notifications + background BLE (iOS bluetooth-central, Android foreground service)
6. iPhone build pipeline (Codemagic unsigned + sideload) and on-device test
7. Android device test, polish, onboarding
