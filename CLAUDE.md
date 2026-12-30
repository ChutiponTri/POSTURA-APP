# Postura — posture tracking app (Flutter) for a BLE IMU necklace

**At the start of every session, read these in order:**
1. `docs/PROGRESS.md` — what's done, what's next, session log
2. `docs/DECISIONS.md` — decisions made + open questions (don't re-litigate decided items)
3. `docs/PLAN.md` — architecture, phases, data model
4. `docs/CLOUD_SYNC.md` — cloud/auth/sync design (quota-optimised)
5. `docs/BLE_PROTOCOL.md` — sensor hardware + wire format
6. `docs/FIRMWARE_PLAN.md` — XIAO firmware: hardware pins, what was changed (F-status table), test steps
7. `docs/POSTURE_ALERTS.md` — pendant posture engine + thresholds/presets (app-tunable via BLE `CFG`)
8. `docs/SRS_PLAN.md` — `Postura SRS.docx` requirements → status + work order + open inputs
9. `docs/HISTORY.md` — local history DB, how score/trends/smart warning/coach are computed, SRS interpretations

**At the end of a work session (or after any decision), update** `docs/PROGRESS.md`
(checkboxes + a dated session-log entry) and `docs/DECISIONS.md`. Dates are absolute (YYYY-MM-DD).

## Constraints (fixed)
- Dev machine: Ubuntu, **no Mac**. Main test target this phase: **Flutter Linux desktop** with the laptop's
  Bluetooth talking to the real sensors. iPhone is the only phone (no Android phone yet).
- **No payments** this phase (no Apple Developer Program, no paid cloud tiers).
- Target UX: **phones and iPads, portrait and landscape**. Linux window defaults to 430×900 (phone-like); resize it to test tablet layouts.
- UI reference: screenshots in `refimg/` (dark charcoal + cyan; coral for bad). Must support **light and dark** via FlexColorScheme.
- Sensor is a **necklace pendant** → must handle swing. Pendant has a **vibration motor** (D7 → AO3400A, per `docs/doc-nrf.pdf` + `doc-esp32.pdf` hardware handoffs); **pendant runs the posture engine and buzzes on its own** (SRS edge autonomy, D-027); the app configures it (`CFG`, `CAL`) and shows state/events.

## Repository layout (since 2026-12-26)
- `postura/` – **the Flutter app** (all `lib/…`, `test/…`, `android|ios|linux/`, `pubspec.yaml`, `env.json` paths below are relative to it). Run every `flutter` command from `postura/`.
- `pendant_core/` – **firmware shared by both pendants** (posture engine + `cfgDefs[]`, commands, packets, motor, sensor loop, config; D-029). Boards implement `include/pendant_board.h` hooks. After any core change rebuild **both** boards (must stay warning-free outside vendored `XIAO/lib`).
- `XIAO/` – XIAO nRF52840 Sense board port (user's own code, PlatformIO, Arduino/Bluefruit, FreeRTOS): `src/{main,setup,board}.cpp`. Build `cd XIAO && ~/.platformio/penv/bin/pio run`.
- `ESP32/` – XIAO ESP32-C6 + MPU-6050 board port (ESP-IDF 5.5 + NimBLE): `src/{main,board}.cpp`, `src/ble.c`, `sdkconfig.defaults`. Build `cd ESP32 && ~/.platformio/penv/bin/pio run`. Serial = USB-JTAG (opening the port resets the C6).
- Protocol: binary v1 + posture/event packets + ASCII commands, see BLE_PROTOCOL.md / FIRMWARE_PLAN.md. Keep firmware and app protocol in sync.
- Root: `docs/`, `supabase/`, `tools/`, `recordings/` (gitignored), `refimg/`, `blechar/`, `.claude/skills/`, `.vscode/launch.json` (cwd = postura).

## Stack
Flutter 3.38 / Dart 3.10 · flutter_riverpod 3 · go_router (StatefulShellRoute) · flex_color_scheme 8 · shared_preferences.
supabase_flutter 2.18 (cloud + auth, publishableKey).
universal_ble 3.5 (BLE, BSD-3, works on Linux/BlueZ — **not** flutter_blue_plus, see D-023) · path_provider.
drift 2.31 + drift_flutter (local SQLite history; codegen: `dart run build_runner build --delete-conflicting-outputs --force-jit` — AOT fails with "build hooks"). Planned: flutter_local_notifications.

**Supabase work:** load the project skills `supabase` and `supabase-postgres-best-practices` (in `.claude/skills/`) first.
Schema lives in `supabase/migrations/`; test any change with `tools/test_migration.py` (throwaway Postgres + RLS tests in `supabase/tests/`).

## Layout of postura/lib/
- `main.dart` – bootstrap, ProviderScope, MaterialApp.router
- `router.dart` – go_router, 4 tab branches
- `shell/app_shell.dart` – responsive nav: <600dp bottom NavigationBar, ≥600dp NavigationRail (extended ≥1100dp)
- `core/theme/` – AppTheme (light/dark), `PostureColors` ThemeExtension (good/warning/bad/track), theme mode provider
- `core/layout/breakpoints.dart` – WindowSize classes, `columnsFor()`
- `core/widgets/` – RingGauge, PageBody (max width 1200), ResponsiveGrid, AppCard, Caption
- `core/config/env.dart` – SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY from dart-define (absent → local-only mode)
- `features/auth/` – AuthController (online/offline/signedOut/localOnly), SignInScreen (sign-up confirm = click email link then Continue, or code once custom SMTP; reset via code)
- `features/consent/` – privacy notice text + version, ConsentController (local + profiles upsert), ConsentScreen
- `features/orgs/` – OrgRepository (RPCs, cached memberships), OrgCard in Settings
- Router gate order: sign-in → consent → app (`router.dart`)
- `features/sensor/` – `data/` (ImuSample, SensorParser for legacy ASCII + binary v1, SensorLink seam over universal_ble), SensorController (scan/connect/auto-reconnect/remember device, 10 Hz UI state, 30 s history), SensorCard + scan sheet (Settings), SensorDebugScreen `/settings/sensor` (live values, chart, raw packets, CSV), CsvRecorder
- `features/sensor/data/pendant_protocol.dart` – posture (0x81)/event (0x82) packets, ReplyAssembler, `PendantCfg` (params mirror XIAO `cfgDefs[]`, presets, validation, CFG command builder); SensorController.command()/applyConfig()/calibrate()/testBuzz() + handshake (TIME, INFO?, CFG?) on connect
- `features/settings/alert_settings_screen.dart` – `/settings/alerts` thresholds/presets/vibration (Save to pendant)
- `features/history/` – `data/history_db.dart` (Drift: hour_buckets, pendant_events, sessions, reflections; `historyDbProvider`), `history_repository.dart` (addStats → sessions + hour buckets, events, queries, CSV; `clockProvider`), `pendant_recorder.dart` (STATS? every 60 s, LOG?/LOG ACK, live events; started by AppShell), `history_math.dart` (D-030 score, hour split), `insights.dart` (rule-based coach, smart-warning hours), `history_providers.dart`, `export.dart`
- `features/profile/persona.dart` – persona (birth year, sex, occupation) → prefs + `profiles`
- `features/{dashboard,trends,coach,settings}/` – screens on real data from the history DB + live pendant state

## Commands
- (in `postura/`) `flutter run -d linux --dart-define-from-file=env.json` (omit the flag for local-only mode) · `flutter test` (renders all tabs at iPhone/iPad × portrait/landscape × light/dark) · `flutter analyze`
- Python tools (from the repo root): `python3 -m venv .venv && .venv/bin/pip install bleak pgserver`
  - BLE sniff: `.venv/bin/python -I tools/ble_sniff.py 8`
  - Pendant commands/stream check (firmware ≥0.2.0): `.venv/bin/python -I tools/pendant.py "INFO?" "BAT?"` (first `SmartHealth*` found; `--name SmartHealth-C6` / `SmartHealth-XIAO` to pick)
  - Migration + RLS test: `.venv/bin/python -I tools/test_migration.py`

## Rules
- Use `context.postureColors` / `Theme.of(context).colorScheme` — never hard-code colours in widgets.
- Every screen must pass `flutter test` at all 4 sizes in both themes (no overflow).
- Dialogs: close with the `showDialog` builder's own context (or from inside the dialog widget), never the screen's context — screens sit in a tab's nested navigator, dialogs on the root one (`'!_debugLocked'` crash otherwise).
- Tests that render the app/Settings must override `sensorLinkProvider` with `test/support/fake_sensor_link.dart` (no real BLE in tests) **and** `historyDbProvider` with `testHistoryDb()` from `test/support/test_db.dart` (in-memory, system libsqlite3.so.0). Fixed dates via `clockProvider`. Widget tests touching the DB alternate `tester.runAsync` and `pump` (see `test/history_test.dart`). Controller logic tests use plain `test()` (fake-async `testWidgets` can stall on await chains); shrink `SensorController.retryDelay`.
- Parser changes: keep `test/sensor_parser_test.dart` green — it replays the real captures in `test/fixtures/`.
- Pendant protocol/config changes: firmware `cfgDefs[]` (`pendant_core/src/posture.cpp`) and app `PendantCfg.params` must match; `test/support/fake_pendant.dart` simulates the firmware — update it with the firmware.
- Any DB change = new file in `supabase/migrations/` + extend `supabase/tests/rls_test.sql` + run `tools/test_migration.py`. Record in CLOUD_SYNC.md which migrations are applied to the live project.
- Raw IMU samples never go to the cloud (see CLOUD_SYNC.md). UI reads from the local DB only.
- Secrets (Supabase URL/anon key) via `--dart-define-from-file=env.json` (gitignored); never commit service keys.
