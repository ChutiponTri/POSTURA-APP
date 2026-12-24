# Progress

## Phase checklist
### Phase 0 — scaffold ✅
- [x] Flutter project in `POSTURA/` (android, ios, linux)
- [x] FlexColorScheme light/dark theme + `PostureColors` extension, theme mode persisted
- [x] Responsive shell (bottom nav / rail), 4 tabs with demo data styled after `refimg/`
- [x] Widget tests: tabs, sign-in, consent, settings+orgs × phone/iPad × orientations × themes — 30 passing
- [x] Linux window 430×900, title "Postura"
- [x] Docs: CLAUDE.md, PLAN, DECISIONS, CLOUD_SYNC, BLE_PROTOCOL, PROGRESS
- [ ] **User action:** install Linux build deps: `sudo apt install clang cmake ninja-build libgtk-3-dev` then `flutter run -d linux`

### Phase 1 — BLE
- [ ] Add flutter_blue_plus; scan by name prefix `SmartHealth` / NUS UUID
- [ ] Connect, subscribe TX, reassemble ASCII lines (legacy) + binary v1 parser
- [ ] Connection state + battery → app bar chip & Settings device card
- [ ] Auto-reconnect, remember last device
- [ ] Debug screen: raw values, packet rate/drops, CSV recording
- [ ] Test both boards (ESP32-C6 not yet sniffed)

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
- nRF52840 firmware truncates each line at 23 bytes (AZ lost), ~3.7 Hz, no gyro (BLE_PROTOCOL.md).
- Linux build deps missing on dev machine (clang, cmake, ninja, GTK3 dev) — `flutter run -d linux` not yet tried.
- Email confirmation is ON in Supabase; templates need `{{ .Token }}` for the in-app code flow.

## Session log
- **2026-12-24** — Chose Flutter; sniffed nRF52840 over BlueZ (found truncation bug); created project, theme, responsive shell, 4 demo screens, layout tests (8/8 pass, analyze clean); wrote plan + cloud sync proposal. Next: user installs Linux deps & answers D-007/D-008/D-010…D-013/D-016; then Phase 1 BLE.
- **2026-12-24 (2)** — Decisions: Supabase, online-first-then-offline auth, multi-device/day, events packed in daily rows, staff (teacher/coach/admin) read access, firmware treated as company-custom/assumed OK. Installed Supabase agent skills (.claude/skills). Wrote + locally tested migration/RLS; added Supabase init, auth controller, sign-in flow, account card; 16/16 widget tests pass, analyze clean. Verified project reachable; migration not applied yet. Next: user applies SQL + email templates + installs Linux deps → Phase 1 BLE on Linux, then Phase 3 Drift + outbox.
- **2026-12-25** — User applied migration 1 (verified). Decided D-017 (consent wording, draft) and D-020 (join code + admin invite). Wrote migration 2 (codes, invites, consent-gated staff access, RPCs) + rewrote RLS tests (pass; verified a broken expectation fails). Added privacy notice/consent screen + router gate, consent→profiles upsert, Settings org card. 30/30 tests, analyze clean. Proposed D-021 (staff dashboard inside this project, web/desktop). Next: user runs migration 2 + email templates + Linux deps; answer D-021; then Phase 1 BLE.
