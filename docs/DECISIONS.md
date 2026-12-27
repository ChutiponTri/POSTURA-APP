# Decisions log

Format: ID · date · status (DECIDED / PROPOSED / OPEN) · decision · why.

## Decided
- **D-001** · 2026-12-24 · DECIDED · **Flutter** for iOS + Android (+ Linux desktop for dev). Why: only option with BLE on Linux desktop (BLE plugin: see D-023) so the real sensor can be tested on Ubuntu without a phone; one codebase; Flutter already installed.
- **D-002** · 2026-12-24 · DECIDED · **Main test target = Linux desktop** this phase; layout verified by widget tests at phone/iPad sizes. Android emulator not used for BLE (no real BLE passthrough).
- **D-003** · 2026-12-24 · DECIDED · **No payments this phase.** iPhone testing via Codemagic free unsigned build + free-Apple-ID sideload, or a borrowed Mac (Xcode + free Apple ID allows `flutter run` over USB, 7-day profiles, 3 apps max).
- **D-004** · 2026-12-24 · DECIDED · Project lives directly in `POSTURA/` (package name `postura`, org `com.postura`), platforms android, ios, linux.
- **D-005** · 2026-12-24 · DECIDED · UI follows `refimg/`; theming via **FlexColorScheme** with light + dark (+ system), user-selectable in Settings. Brand cyan `#00E5F0` (dark) / teal `#00838F` (light), coral for bad.
- **D-006** · 2026-12-24 · DECIDED · Responsive: <600dp bottom nav + 1 column; ≥600dp NavigationRail + 2 columns; ≥1000dp 3 columns; content max width 1200. Riverpod 3 + go_router.
- **D-009a** · 2026-12-24 · DECIDED · **Local DB = Drift (SQLite)** — typed, reactive streams for UI, SQL aggregates, works on Linux/iOS/Android. (Isar rejected: maintenance uncertain; Hive: no queries.)
- **D-014** · 2026-12-24 · DECIDED · No vibration motor → no haptic settings; alerts are phone notifications. Sensor worn as necklace → engine must handle swing (see PLAN.md).
- **D-015** · 2026-12-24 · DECIDED · Raw IMU samples never leave the device; cloud gets aggregates only; UI reads only local DB (see CLOUD_SYNC.md principles).

- **D-007** · 2026-12-24 · DECIDED (for now) · Firmware is the company's custom firmware; **no source available**. This phase focuses on software and assumes the firmware is OK. App parses the current ASCII format (and is ready for a better one). If posture detection fails because of the firmware (AZ truncation, ~3.7 Hz, no gyro — see BLE_PROTOCOL.md), revisit with the firmware owner later.
- **D-008** · 2026-12-24 · DECIDED · Cloud = **Supabase** (project ref `qwdrxjbtdczuaopngbvk`). URL + publishable key in gitignored `env.json`; app runs local-only without it. Supabase agent skills installed in `.claude/skills/` (`supabase`, `supabase-postgres-best-practices`) — load them before any Supabase/SQL work.
- **D-010** · 2026-12-24 · DECIDED · Auth is required for the cloud, **first sign-in must be online**, then the app keeps working offline for the remembered user (`AuthMode.offline`). Data created offline waits in the local outbox and is pushed when a valid session is back. No guest mode (except dev local-only mode when env.json is absent).
- **D-011** · 2026-12-24 · DECIDED · **A user may record with 2+ devices on the same day** → `daily_summaries` PK is `(user_id, day, device_id)`; day totals = sum over devices (computed client-side / in views).
- **D-012** · 2026-12-24 · DECIDED (delegated to Claude) · Slouch/warning events are **packed into the `events` jsonb column of the daily_summaries row** (`[[start_sec_of_day, dur_s, state, peak_ddeg], …]`, capped ~500/day). Zero extra rows or requests; teachers still get a timeline. Individual `posture_events` table stays local-only.
- **D-013** · 2026-12-24 · DECIDED · **Teachers, coaches and admins can read** data of members in the same organization (`organizations` + `memberships(role: member|coach|teacher|admin)`), enforced by RLS via `private.viewable_user_ids()`. Staff can never write/delete user data. Org/membership management is done in the Supabase dashboard for now; join-by-code + staff web dashboard later.
- **D-016** · 2026-12-24 · DECIDED (default) · v1 login = **email + password**, sign-up confirmation and password reset by **6-digit email code** (works on Linux without deep links). Google later; Sign in with Apple postponed (needs paid Apple account).
- **D-018** · 2026-12-24 · DECIDED · Server sets `updated_at` (trigger) so delta pulls are immune to phone clock skew; pulls use a small overlap window and idempotent local upserts.
- **D-019** · 2026-12-24 · DECIDED · One local DB file per user (`postura_<userId>.sqlite`) so a different account on the same phone never mixes data; signing out keeps unsynced rows for that user.

- **D-017** · 2026-12-25 · DECIDED (draft text) · In-app **privacy notice + consent** before first use (`lib/features/consent/privacy_notice.dart`, version `2026-12-25`): what stays on phone, what uploads, who can see it, not a medical device, choices, minors need guardian agreement. Two checkboxes (agree + age/guardian). Accepted version stored locally per user and in `profiles.privacy_version/privacy_accepted_at`; bumping the version re-asks everyone. **Text is a draft — have it reviewed before release.**
- **D-020** · 2026-12-25 · DECIDED · Join an organization **both ways**: (a) student enters the admin's 8-char join code (consent given in the join dialog), (b) admin adds an existing account by email → **pending invitation** the student must accept in the app. Staff see a student's data only while both memberships are active (`share_consent_at` set); leaving = consent withdrawn, access ends immediately. Anyone signed in can create an org (max 20) and becomes its admin. RPCs in migration `20261225090000_orgs_invites_consent.sql`.

- **D-023** · 2026-12-26 · DECIDED · BLE plugin = **universal_ble** (BSD-3) instead of flutter_blue_plus. Why: flutter_blue_plus 2.x is no longer under an OSI licence (pub.dev shows `license:unknown`; commercial use may need a paid licence), conflicting with "no payments". universal_ble supports Android/iOS/Linux (BlueZ) with scan filters, MTU, notifications. Hidden behind `SensorLink` so it can be swapped.
- **D-024** · 2026-12-27 · DECIDED · Auth email via **Resend SMTP on the user's own domain** (sender e.g. `noreply@mail.<domain>`), so templates carry a 6-digit `{{ .Token }}`; email confirmation stays required. Why: own-domain sender, good deliverability, one-click Supabase integration; free tier ≈100/day · 3,000/month is enough for dev/pilot. (Briefly chose Gmail SMTP on 2026-12-26, switched back.) Revisit if >100 auth emails/day (Brevo free 300/day or paid).

## Proposed
- **D-021** · 2026-12-25 · PROPOSED (awaiting user OK) · **Staff dashboard lives in this Flutter project** as a role-gated `/staff` route section (shown only to coach/teacher/admin), responsive from iPad to PC (table/master-detail layouts at ≥1000dp). PC access via Flutter **web** build (add `web` platform) and/or Linux/Windows desktop; optional separate entrypoint `lib/main_staff.dart` so the web build excludes BLE. Why: shared auth, models, theme, Supabase client and RLS; one codebase to keep correct.

## Open
- **D-022** · OPEN · Data retention periods for cloud data and an in-app "delete my account" flow (needs an Edge Function using the service role).
