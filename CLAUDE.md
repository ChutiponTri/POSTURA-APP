# Postura — posture tracking app (Flutter) for a BLE IMU necklace

**At the start of every session, read these in order:**
1. `docs/PROGRESS.md` — what's done, what's next, session log
2. `docs/DECISIONS.md` — decisions made + open questions (don't re-litigate decided items)
3. `docs/PLAN.md` — architecture, phases, data model
4. `docs/CLOUD_SYNC.md` — cloud/auth/sync design (quota-optimised)
5. `docs/BLE_PROTOCOL.md` — sensor hardware + wire format

**At the end of a work session (or after any decision), update** `docs/PROGRESS.md`
(checkboxes + a dated session-log entry) and `docs/DECISIONS.md`. Dates are absolute (YYYY-MM-DD).

## Constraints (fixed)
- Dev machine: Ubuntu, **no Mac**. Main test target this phase: **Flutter Linux desktop** with the laptop's
  Bluetooth talking to the real sensors. iPhone is the only phone (no Android phone yet).
- **No payments** this phase (no Apple Developer Program, no paid cloud tiers).
- Target UX: **phones and iPads, portrait and landscape**. Linux window defaults to 430×900 (phone-like); resize it to test tablet layouts.
- UI reference: screenshots in `refimg/` (dark charcoal + cyan; coral for bad). Must support **light and dark** via FlexColorScheme.
- Sensor is a **necklace pendant** → must handle swing; **no vibration motor** → alerts are phone-side only.

## Stack
Flutter 3.38 / Dart 3.10 · flutter_riverpod 3 · go_router (StatefulShellRoute) · flex_color_scheme 8 · shared_preferences.
supabase_flutter 2.18 (cloud + auth, publishableKey).
Planned: flutter_blue_plus (BLE, works on Linux), drift (local SQLite), flutter_local_notifications.

**Supabase work:** load the project skills `supabase` and `supabase-postgres-best-practices` (in `.claude/skills/`) first.
Schema lives in `supabase/migrations/`; test any change with `tools/test_migration.py` (throwaway Postgres + RLS tests in `supabase/tests/`).

## Layout of lib/
- `main.dart` – bootstrap, ProviderScope, MaterialApp.router
- `router.dart` – go_router, 4 tab branches
- `shell/app_shell.dart` – responsive nav: <600dp bottom NavigationBar, ≥600dp NavigationRail (extended ≥1100dp)
- `core/theme/` – AppTheme (light/dark), `PostureColors` ThemeExtension (good/warning/bad/track), theme mode provider
- `core/layout/breakpoints.dart` – WindowSize classes, `columnsFor()`
- `core/widgets/` – RingGauge, PageBody (max width 1200), ResponsiveGrid, AppCard, Caption
- `core/config/env.dart` – SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY from dart-define (absent → local-only mode)
- `features/auth/` – AuthController (online/offline/signedOut/localOnly), SignInScreen (code-based confirm/reset)
- `features/consent/` – privacy notice text + version, ConsentController (local + profiles upsert), ConsentScreen
- `features/orgs/` – OrgRepository (RPCs, cached memberships), OrgCard in Settings
- Router gate order: sign-in → consent → app (`router.dart`)
- `features/{dashboard,trends,coach,settings}/` – screens (currently demo data)

## Commands
- `flutter run -d linux --dart-define-from-file=env.json` (omit the flag for local-only mode) · `flutter test` (renders all tabs at iPhone/iPad × portrait/landscape × light/dark) · `flutter analyze`
- Python tools: `python3 -m venv .venv && .venv/bin/pip install bleak pgserver`
  - BLE sniff: `.venv/bin/python -I tools/ble_sniff.py 8`
  - Migration + RLS test: `.venv/bin/python -I tools/test_migration.py`

## Rules
- Use `context.postureColors` / `Theme.of(context).colorScheme` — never hard-code colours in widgets.
- Every screen must pass `flutter test` at all 4 sizes in both themes (no overflow).
- Any DB change = new file in `supabase/migrations/` + extend `supabase/tests/rls_test.sql` + run `tools/test_migration.py`. Record in CLOUD_SYNC.md which migrations are applied to the live project.
- Raw IMU samples never go to the cloud (see CLOUD_SYNC.md). UI reads from the local DB only.
- Secrets (Supabase URL/anon key) via `--dart-define-from-file=env.json` (gitignored); never commit service keys.
