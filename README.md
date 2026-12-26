# POSTURA

Posture tracking with a BLE IMU necklace pendant.

| Folder | What |
|---|---|
| `postura/` | Flutter app (iOS, Android, Linux desktop for dev) |
| `hardwareESP32/` | ESP32-C6 pendant firmware (added separately) |
| `hardwarenrf/` | nRF52840 pendant firmware (added separately) |
| `supabase/` | Cloud schema migrations + RLS tests |
| `tools/` | Python helpers: BLE sniff/capture, migration test |
| `docs/` | Plan, decisions, progress, cloud sync, BLE protocol |
| `refimg/`, `blechar/` | UI reference screenshots, nRF Connect screenshots |

Run the app: `cd postura && flutter run -d linux --dart-define-from-file=env.json`
