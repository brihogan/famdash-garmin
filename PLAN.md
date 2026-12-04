# FamDash — Garmin Instinct 3 app for the FamilyDash dashboard

A Connect IQ watch-app that pulls per-user stats (money, tickets, badge/task
progress) from **dash.straychips.com** (the FamilyDash app, a separate private
repo). Read-only first; write later.

---

## Key finding: TRMNL is *push*, not *pull*

The TRMNL e-ink integration does **not** expose a feed we can read. It's a
fire-and-forget webhook: when the dashboard loads, the server *pushes* a
compact JSON blob to TRMNL's webhook URL (`pushToTrmnl()` in
`server/src/services/trmnlService.js`), throttled to once / 5 min, capped at
2 KB.

So the watch can't subscribe to that stream. **But** the data-builder behind it —
`buildDashboardPayload(familyId)` — is exactly the per-user summary we want, and
it's pure/reusable. The "piggyback" is: reuse that data logic (or the richer
`/api/dashboard` builder) behind a **new GET endpoint the watch can poll**.

The watch reaches the server through the phone's Garmin Connect Mobile (it
proxies `Communications.makeWebRequest`). `dash.straychips.com` is public HTTPS,
so that path already works — no LAN/VPN needed.

---

## Architecture

```
Instinct 3  ──BLE──▶  phone (Garmin Connect Mobile)  ──HTTPS──▶  dash.straychips.com
  FamDash app            (proxies makeWebRequest)                  GET /api/device/dashboard
                                                                   header: X-Api-Key: <family key>
                                                                   └─▶ buildDashboardPayload(familyId)
```

Two pieces of work:

1. **FamilyDash** — add a read-only, API-key'd JSON endpoint (small).
2. **FamDash** (this folder) — a new Connect IQ watch-app (mirrors `voidlog`).

---

## Phase 1 — Read-only (this build)

### A. FamilyDash server changes (small, additive, low-risk)

1. **Per-family device key.** Add `families.device_api_key TEXT` (random 32-hex,
   generated on demand). The key *is* the credential — same trust model as the
   existing TRMNL webhook URL. Read-only scope, so leakage exposes view-only data.
2. **New endpoint** `GET /api/device/dashboard`
   - Auth: `X-Api-Key` header → look up family by key (constant-time compare); 401 if missing.
   - Body: reuse the existing dashboard data. Return a **clean, watch-friendly**
     shape (not the 2 KB-truncated TRMNL tile arrays). Per user:
     `{ name, emoji, isParent, money, tickets, choreDone, choreTotal,
        taskSets:[{name, emoji, done, total}], trophyCount, latest }`.
   - No 2 KB cap — a watch can take ~5–10 KB; send full task-set names.
3. **Settings UI** — surface/rotate the key in family settings (next to the TRMNL
   webhook field in `routes/family.js` + the client settings page).
4. Rate-limit the route (reuse the `express-rate-limit` pattern already in `app.js`).

> Net: ~1 migration + ~1 route file + a settings field. Reuses existing SQL.

### B. FamDash Connect IQ app (mirrors `voidlog`)

```
FamDash/
├── manifest.xml          # type=watch-app, product instinct3solar45mm, uses-permission Communications
├── monkey.jungle         # project.manifest = manifest.xml
├── build.sh / run.sh     # copy from voidlog (SDK 9.2.0, Java 17, -d instinct3solar45mm)
├── developer_key.der     # copy from voidlog
├── send / send.c         # MTP sideloader, copy from voidlog
├── source/
│   ├── FamDashApp.mc      # AppBase entry; kicks first fetch; returns list view
│   ├── ApiClient.mc       # makeWebRequest GET + X-Api-Key header + onResponse (template: voidlog/Syncer.mc)
│   ├── DashStore.mc       # holds parsed users[]; cache last-good in Application.Storage
│   ├── ListView.mc        # scrollable member list (name / $ / 🎟 / chores)
│   ├── ListDelegate.mc    # UP/DOWN scroll, SELECT→detail, UP-hold→refresh
│   ├── DetailView.mc      # one user: money, tickets, chores, task-set %s, trophies
│   └── DetailDelegate.mc  # BACK→list
└── resources/
    ├── settings/settings.xml + properties.xml   # Base URL + API Key (editable in Garmin Connect Mobile)
    ├── strings/strings.xml
    └── drawables/launcher_icon.png
```

**HTTP call (from `voidlog/source/Syncer.mc` template):**
```monkeyc
var options = {
  :method => Communications.HTTP_REQUEST_METHOD_GET,
  :headers => { "X-Api-Key" => apiKey },
  :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
};
Communications.makeWebRequest(url, null, options, method(:onResponse));
// onResponse(code, data): 200 → data is a parsed Dictionary; cache + requestUpdate()
```

**UI flow**
- Launch → fetch → **member list** (UP/DOWN scroll, pending/last-updated hint).
- SELECT a member → **detail**: money, tickets, chores done/total, each task-set
  with done/total (+ % bar), trophy count, latest activity. BACK → list.
- UP-hold (or a menu item) → manual refresh. Show last-good cache offline.

**Build / run** (same as voidlog):
- `./build.sh` → `bin/FamDash.prg`
- `./run.sh` → launches ConnectIQ sim + `monkeydo`
- Real watch: `./send` (libmtp) pushes `.prg` to `GARMIN/Apps`.

---

## Phase 2 — Write (later, deferred)

Goal: adjust money/tickets, check off chores/steps from the watch.

- Writes need stronger auth than a shared read key (per-user, revocable). Options:
  device-scoped token tied to a user + on-watch PIN, or a short-lived token minted
  in the app's settings flow.
- The mutation endpoints largely **already exist** (JWT+role gated):
  `routes/chores.js`, `routes/tickets.js`, `routes/userTasks.js`,
  `routes/taskSets.js`. Phase 2 = add a device-token write path / scope to them.
- Instinct input is limited (4 buttons, no touch) → writes should be confirm-style
  (e.g. "check off step? START=yes") rather than free numeric entry. Money edits
  probably stay parent-only with +/- increments.

---

## Decisions (resolved) + build status

1. **Read auth** — per-family read-only API key. ✅ Built. Stored hashed in a new
   `device_tokens` table (not a single column) so Phase 2 per-user **write**
   tokens are additive: a new row with `user_id` set + `scope='read,write'`, same
   `requireDeviceToken(scope)` middleware. No re-keying later.
2. **Endpoint shape** — dedicated clean `/api/device/dashboard`. ✅ Built. Reuses
   the extracted `dashboardService.buildFamilyDashboard()` (also used by the web
   dashboard), so the watch mirrors the website. No 2 KB cap.
3. **Scope of v1 list** — all family members (parents + kids). ✅ Built.

### Built (Phase 1, read-only)
- **FamilyDash server:** migration v85 (`device_tokens`), `middleware/deviceAuth.js`,
  `services/dashboardService.js` (extracted from `routes/dashboard.js`),
  `routes/device.js`, rate-limited registration in `app.js`, parent
  `device-tokens` management in `routes/family.js`, `scripts/make-device-token.js`.
  Verified by curl: 200 + correct JSON with a valid key, 401 without.
- **FamDash watch app:** full source under `source/`, builds to `bin/famdash.prg`.
  UI states verified in the simulator; `apiKey=demo` renders sample data offline.

### Verification caveat
Garmin requires **HTTPS** for `makeWebRequest`, so the simulator can't hit a local
`http://localhost` server (returns `-1001`). Live data was therefore **not**
exercised end-to-end in the sim (the local server was deliberately not exposed to
the internet). The path is validated indirectly: server JSON is curl-correct, the
watch UI renders, and the request code matches voidlog's proven HTTPS pattern.
Full end-to-end confirmation happens once the server changes are deployed to
`https://dash.straychips.com` and a real token is set on the watch.
