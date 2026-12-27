# Cloud, auth & sync design (quota-optimised)

Status (2026-12-24): **decided** (DECISIONS.md D-008, D-010–D-013, D-016, D-018, D-019).
- Schema: `supabase/migrations/20261224120000_init.sql`, tested locally with `tools/test_migration.py` (RLS tests in `supabase/tests/rls_test.sql`, all passing).
- **Not yet applied to the Supabase project** — see "Setup steps" below.
- Flutter: Supabase init + auth (online first sign-in, offline continuation) done; Drift outbox and sync service are Phase 3/4.

## Principles
1. **Local-first.** Drift is the source of truth; every screen reads only from the local DB → rendering costs **0 network reads**.
2. **Never upload raw IMU samples** (50 Hz ≈ 4.3 M samples/day). Cloud stores aggregates only.
3. **Upload small, idempotent aggregates**: one `daily_summaries` row per user/day/device (24 hourly buckets + packed events in JSON), *upserted* repeatedly (same row).
4. **Batch, don't stream.** An outbox marks dirty rows; one sync = at most one bulk upsert per table (≤5 requests).
5. **Sync triggers**: session end, app → background, every 15 min while foreground *and* dirty, pull-to-refresh, sign-in/session restored. Debounced ≥60 s. No dirty rows → no request.
6. **Delta pulls only**: `updated_at > cursor − 5 s` (server-set timestamps; overlap + idempotent local upsert), explicit column lists, on sign-in/new device and at most every 6 h. No polling, **no Realtime subscriptions**.
7. **Conflicts**: daily rows/sessions have a single writer (the recording device) → no conflicts. Reflections/profile: last upload wins. Client-generated UUIDs make retries idempotent. Soft delete via `deleted_at`.
8. **Small payloads**: integer seconds, angles in 0.1° ints, compact arrays in JSON.

## Offline auth flow (D-010)
```
first launch ──► Sign-in screen (needs internet) ──► session saved + user remembered (prefs)
later launches ─► session valid?  yes → AuthMode.online  (sync allowed)
                                no  → remembered user? yes → AuthMode.offline (app works, outbox fills)
                                                      no  → Sign-in screen
offline → online: supabase_flutter refreshes the token automatically → AuthMode.online → SyncService drains the outbox
server rejects refresh token (password changed / user removed) → signedOut event → Sign-in screen; unsynced rows kept in that user's DB file
```
Code: `lib/features/auth/auth_controller.dart` (`AuthMode.localOnly | signedOut | online | offline`), router redirect in `lib/router.dart`.

## Volume estimate per active user/day
| Data | Rows/day | Cloud? |
|---|---|---|
| raw samples | ~2–4 M | ❌ never |
| minute buckets | ≤1 440 | ❌ local only (90-day retention) |
| posture events | 20–100 | packed into `daily_summaries.events` (no extra rows) |
| sessions | 3–8 | ✅ |
| daily summary | 1 per device (upserted ~10–30×) | ✅ |
| reflection | 0–1 | ✅ |
→ **~10–40 small requests/day/user, ~3–6 KB/day/user, ~1–2 MB/user/year.** Free tier (500 MB DB) ≈ hundreds of user-years.
Staff reads: one query per student-range, e.g. `daily_summaries?user_id=eq.X&day=gte.D1&select=day,device_id,score,…` (PK index).

## Organizations & consent (migration 2)
| RPC | Who | Effect |
|---|---|---|
| `create_organization(name)` → (org_id, join_code) | any signed-in user (≤20 orgs) | creates org, caller = active admin |
| `join_organization(code)` | any signed-in user | active member (also accepts a pending invite) |
| `admin_invite_member(org, email, role)` → invited/updated/not_found | org admin | pending membership |
| `accept_invitation(org)` / `leave_organization(org)` | the invited/member user | activate / withdraw consent (last admin can't leave while others remain) |
| `admin_set_role`, `admin_remove_member`, `admin_regenerate_join_code` | org admin | management |
| `my_memberships()` | self | own orgs incl. pending invites |
| `org_members(org)` | staff of that org | members with email; names hidden while pending |
Join codes are in `organization_codes` (readable by admins only). All RPCs: SECURITY DEFINER, empty search_path, explicit `auth.uid()` checks, EXECUTE only for `authenticated`.
App: one `my_memberships` call when Settings opens or after a change; result cached locally for offline display.

## Schema summary (see migrations for details)
| Table | Key | Notes |
|---|---|---|
| organizations | id | read by members |
| memberships | (org_id, user_id) | role member/coach/teacher/admin, invited_by, share_consent_at (null = pending); changed only via RPCs |
| organization_codes | org_id | 8-char join code; admins only |
| profiles | id = auth.uid | display_name, occupation, birth_year, settings, privacy_version, privacy_accepted_at (upserted when consent is accepted → creates the row) |
| devices | id (client UUID) | ble_name, model, fw, last_seen_at |
| daily_summaries | (user_id, day, device_id) | totals, score, `hourly` [[good,warn,slouch,moving,mean_ddeg]×24], `events` [[start_s,dur_s,state,peak_ddeg]…] |
| sessions | id (client UUID) | started/ended, label, score, stats, deleted_at |
| reflections | (user_id, day) | factors[], note |
- Every table: RLS on; owner full CRUD; staff **select only** via `private.viewable_user_ids()` (SECURITY DEFINER in unexposed `private` schema, scoped to `auth.uid()`, executable only by `authenticated`).
- `anon` has no table access. Explicit grants (new tables may not be auto-exposed to the Data API).
- Indexes: `(user_id, updated_at)` for delta pulls on all synced tables; FK indexes.

## Setup steps (user, once)
1. **Apply schema** (in order): Supabase Dashboard → SQL Editor → paste and run each file in `supabase/migrations/`:
   - `20261224120000_init.sql` — ✅ applied 2026-12-25 (verified: all 7 tables exist, anon gets 401)
   - `20261225090000_orgs_invites_consent.sql` — ⏳ not applied yet
   (Later: install Supabase CLI, `supabase link`, `supabase db push` — or connect the Supabase MCP server so Claude can apply/verify.)
2. **Email templates** (Auth → Email Templates): add `{{ .Token }}` to **Confirm signup** and **Reset password** so the app's 6-digit-code flows work (no deep links needed on Linux).
   Dev shortcut: Auth → Providers → Email → turn off "Confirm email".
   - **Templates are locked (read-only) until Custom SMTP is enabled** (Supabase policy since 2024-09). Verified by user 2026-12-25.
   - **Chosen (D-024): Resend SMTP on own domain.** Resend → Domains → add subdomain (e.g. `mail.<domain>`) → add its SPF TXT, DKIM TXT (`resend._domainkey…`), MX records (+ optional `_dmarc` TXT `v=DMARC1; p=none;`) → Verified. Then either Resend → Settings → Integrations → Supabase (auto-fills), or Supabase → Authentication → Emails → SMTP Settings: host `smtp.resend.com`, port `465`, user `resend`, password = Resend API key (`re_…`, sending access), sender `noreply@mail.<domain>`, name `Postura`. Keep "Confirm email" ON. Status: **in progress (user setting up)**.
   - Templates (Authentication → Emails → Templates): **Confirm signup** and **Reset password** must contain `{{ .Token }}` (6-digit code; app uses `verifyOTP` types `email` / `recovery`). Link (`{{ .ConfirmationURL }}`) not needed. Email OTP length 6, expiry 3600 s.
   - Path: Dashboard → Authentication → Emails → Templates → "Confirm signup" / "Reset Password" → put `{{ .Token }}` in the body → Save.
   - Code length = Authentication → Sign In / Providers → Email → "Email OTP Length" (app accepts ≥6).
   - Built-in mailer (free) is rate-limited and only delivers to the project's team-member addresses → solved by custom SMTP above. Resend free ≈ 100/day · 3,000/month; Supabase "Emails sent" rate limit adjustable under Authentication → Rate Limits. Debug delivery in Resend → Emails and Supabase → Logs → Auth.
3. **Free-tier pause**: project pauses after 7 days without activity — open the dashboard or use the app weekly.
4. Organizations are managed in the app: Settings → Class / Organization → Create (you become admin and get a join code). Admin-add by email: `select admin_invite_member('<org_id>', 'student@example.com', 'member');` until the staff dashboard exists.

## Verified 2026-12-24
- Project reachable with the publishable key; email auth enabled; email confirmation ON (autoconfirm false).
- `daily_summaries` not found (PGRST205) → migration not applied yet.
