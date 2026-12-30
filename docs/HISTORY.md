# Local history, score, coach (Phase 3, since 2026-12-29)

Where the app's real data comes from and how each SRS app requirement is computed.
Code: `postura/lib/features/history/` (+ `features/profile/persona.dart`). Decisions: D-032 … D-035.

## Data flow (D-032)
```
pendant (runs the engine, D-027)                         app (postura/lib/features/history/)
  STATS?  up, good/warn/slouch/moving/nocal s, ─────►  PendantRecorder (on connect + every 60 s)
          episodes, alerts, acks, bat0, bat                └► HistoryRepository.addStats
  LOG?    buffered event packets (offline)     ─────►        ├ sessions        (1 row per power-on)
  live    event packets 0x82                   ─────►        ├ hour_buckets    (s per state per clock hour)
  LOG ACK <max id>   ◄──── after LOG? replay is stored        └ pendant_events  (ALERT/END/ACK/SNOOZE/LOWBAT)
                                                          Dashboard / Trends / Coach read the DB only (streams)
```
- **Session = pendant power-on → power-off** (SRS "session = power on → off"). Identified by
  `start = now − up`. Same session if the start differs by ≤ 30 s and `up` grew; otherwise a new row.
- **Hour buckets**: the counter *difference* since the last reading is spread evenly over the clock hours
  between the two readings. The first reading of a session spreads everything since power-on (the phone may
  have been away). A pendant reboot never makes negative time (new session).
- **Events**: insert-or-ignore on (device, event id, time), so a `LOG?` replay never doubles. Events from before
  the pendant's clock was set (`synced` = 0, time = uptime s) are dated as session start + uptime.
- Raw IMU samples are never stored (except explicit CSV recordings). DB = drift `postura_history.sqlite`
  (Linux: `~/Documents/`). Still one DB per phone. D-019's file-per-user and the cloud outbox come with
  Phase 4 sync.

## Requirement → implementation (interpretations are D-033)
| SRS item | How |
|---|---|
| Current posture | Dashboard ring = pendant state (GOOD / WARNING / SLOUCH / MOVING / CALIBRATE / NO DEVICE) + ° from neutral; full ring = upright, empty at 1.5 × slouch angle |
| Warning feedback (dismiss in app or auto on correction) | While slouching: "Buzz in N s" / "Buzzed N× — sit up to stop", **Dismiss** (`ACK`) and **Snooze 30 min** (`SNOOZE 30`); "Resume alerts" (`SNOOZE 0`). Sitting up ends it on the pendant by itself |
| Posture score | D-030 over the day's hour buckets: 100 × (GOOD + ½ WARNING) / (GOOD + WARNING + SLOUCH); < 60 s tracked → "—". Goal 90 |
| Statistics / slouch count | slouch count = END events of the day; alignment = GOOD time + % of tracked time |
| Trends day / week / month | Day = 24 hourly score bars; Week = 7, Month = 30 daily bars. Red = **spike** (score < 60) → "SLOUCH SPIKE DETECTED". Average vs the previous period of the same length |
| Weekly average | mean of the daily scores of the last 7 days that have a score (dashboard: vs the 7 days before) |
| Smart warning | **Heads-up banner** on the dashboard during an hour of the day when the user *usually* slouches: over the previous 7 days, ≥ 2 days with ≥ 15 min tracked in that hour and average score < 70. Switch in Settings → Posture alerts ("Smart warnings", default on). Push notifications come in Phase 5 |
| Session log + rating | Trends → Session Log (time of day, duration, slouch episodes, battery used, score). Tap → 1–5 stars + name (e.g. "Desk work") |
| Daily reflection | Coach → factor chips (Desk Work, Driving, Stress, Gaming, Phone Use, Fatigue + "Other" free text) + note, one row per day; Trends shows the most frequent factor of the period |
| AI advice / coach | **Rule-based** (no paid API this phase). See "Coach rules" |
| Persona (age, sex, job) | Settings → Profile: birth year, sex, occupation. Stored on the phone; when signed in → `profiles.birth_year`, `profiles.occupation`, `profiles.settings.sex` (no migration). Privacy notice v2026-12-29 mentions sex (re-consent) |
| Data history export (CSV / Excel) | Settings → Your data, or Trends → Export: `Documents/Postura export YYYY-MM-DD/` with `hourly.csv`, `sessions.csv`, `events.csv`, `reflections.csv` (UTF-8, opens in Excel) |
| Admin analytics inputs (SRS §5) | already captured per session: duration, battery start/end, episodes, alerts, app dismissals, reaction time per episode (END event). Upload = Phase 4 |

## Coach rules (`insights.dart`)
- Worst 2-hour window of the day (≥ 10 min tracked, lowest score; ties → the window with more data) → highlighted
  "between 2 PM and 4 PM" when below the day score.
- Recommendation, first match: average reaction > 30 s → stronger vibration / Strict preset · ≥ 3 episodes and
  most dismissed → Gentle preset · slouch > 30 % of tracked → "Thoracic mobility needed" (thoracic stretch) ·
  ≥ 8 episodes → micro-breaks (chin tucks) · score ≥ 90 → keep it up · else keep building the habit.
- Exercise card: thoracic stretch / chin tucks / shoulder-blade squeeze, guided 2-minute timer with steps.
- Ergonomic tip: worst window after noon → micro-breaks; heavy slouch → monitor height; else chair support.

## Known limits / next
- **Pendant on the desk or in a bag counts as slouching** (seen 2026-12-29: XIAO lying at 105° → score 0).
  Needs an off-body state in the firmware (e.g. tilt > 75° for > 10 s, or no micro-motion for minutes →
  not counted, no buzz). Proposed as F16 (FIRMWARE_PLAN.md).
- Minute resolution only while connected (60 s polls). Time while the phone was away is spread evenly over
  that gap. A flash log of minute summaries (F12) would make it exact.
- Smart warning = in-app banner only. Phone notifications plus pre-emptive CFG changes come in Phase 5.
- No "delete history" button yet (D-022 covers retention and account deletion).
