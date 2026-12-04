# FamDash — Garmin Instinct 3 app for the FamilyDash dashboard

A Connect IQ **watch-app** that shows, per family member, their money, tickets,
today's chores, badge/task-set progress, and trophies — pulled read-only from
**dash.straychips.com** (the FamilyDash app). Built to mirror the
[waterlog](https://github.com/brihogan/waterlog) app's toolchain.

Status: **Phase 1 (read-only) built.** Writes are sketched in [PLAN.md](PLAN.md)
but not implemented.

---

## How it works

```
Instinct 3 ──BLE──▶ phone (Garmin Connect) ──HTTPS──▶ dash.straychips.com
  FamDash app          proxies makeWebRequest           GET /api/device/dashboard
                                                         header: X-Api-Key: <token>
```

- The watch issues `Communications.makeWebRequest` (GET). Garmin requires
  **HTTPS** for this, so the watch only ever talks to `https://dash.straychips.com`
  (or any HTTPS host you configure). Plain `http://` — including a `localhost`
  dev server — is rejected by the device/simulator (error `-1001`).
- The server side lives in the FamilyDash repo:
  - `server/src/routes/device.js` — `GET /api/device/dashboard`
  - `server/src/middleware/deviceAuth.js` — `X-Api-Key` device-token auth
  - `server/src/services/dashboardService.js` — shared builder (also used by the
    web dashboard), so the watch shows exactly what the website shows
  - migration **v85** adds the `device_tokens` table

### Response shape (compact, self-describing)
```json
{
  "family": "Smith Family",
  "generatedAt": "2026-06-20T13:27:05Z",
  "users": [
    { "id": 50, "name": "Ada", "emoji": "", "isParent": false,
      "balanceCents": 1250, "tickets": 8, "choreDone": 3, "choreTotal": 5,
      "trophies": 2,
      "taskSets": [ { "name": "Baking Badge", "emoji": "", "done": 6, "total": 9 } ],
      "activity": "Finished dishes" }
  ]
}
```

---

## On-watch UI

- **List** — scrollable family members. UP/DOWN move the selection, the focused
  member shows `$balance  tickets  chores`, their initial renders in the
  upper-right sub-display circle. **START** opens detail; **MENU** (UP-hold)
  refreshes.
- **Detail** — one member: large balance, then tickets / chores / trophies, then
  each task set as `name  done/total`. UP/DOWN switch members; **BACK** returns.
- Last good response is cached (`Application.Storage`) and shown instantly on
  open; a `*` next to the family name means it's cached / a refresh is pending.

---

## Settings (Garmin Connect → FamDash)

| Setting | Default | Notes |
|---|---|---|
| Dashboard URL | `https://dash.straychips.com` | base URL; endpoint path is fixed |
| Device API key | *(empty)* | per-family read token (see below) |

Set the API key to **`demo`** to render built-in sample data with no network —
useful for a first look or for simulator screenshots.

---

## Getting an API key

The key is a per-family, read-only device token. Mint one from the FamilyDash repo:

```bash
cd path/to/FamilyDash
node --env-file=.env scripts/make-device-token.js [familyId] ["label"]
```

It prints the token **once** — paste it into the watch's "Device API key" setting.
Only a sha-256 hash is stored server-side; a lost token must be re-minted.

Or, in the dashboard UI: **Settings → Integrations → Garmin Watch (FamDash)** —
generate / copy / revoke keys (parent only). Backed by
`GET/POST/DELETE /api/family/device-tokens`.

---

## Build / run / sideload

```bash
./build.sh                 # -> bin/famdash.prg  (SDK 9.2.0, Java 17, instinct3solar45mm)
./run.sh                   # launch ConnectIQ simulator + load the app
```

Real watch (MTP, same as voidlog): compile `send.c` and push `bin/famdash.prg`
to the watch's `GARMIN/Apps` folder. (`send.c` is copied from voidlog; build it
with `cc send.c -o send $(pkg-config --cflags --libs libmtp)` after
`brew install libmtp`.)

Because the device requires HTTPS, you can't exercise live data against a local
`http://localhost` server in the simulator — use `apiKey = demo`, or test against
the deployed HTTPS dashboard.

---

## Files

```
manifest.xml              watch-app, instinct3solar45mm, uses-permission Communications
source/FamDashApp.mc      entry; creates the shared DashClient, opens the list
source/DashClient.mc      makeWebRequest GET + X-Api-Key, JSON parse, cache, demo data
source/ListView.mc        member list + ListDelegate (UP/DOWN/START/MENU)
source/DetailView.mc      per-member detail + DetailDelegate (UP/DOWN/BACK)
source/Fmt.mc             money / initial / clip helpers
source/Config.mc          DEFAULT_BASE_URL fallback
resources/settings/*      baseUrl + apiKey (editable in Garmin Connect)
```
