# Beta Security Audit Toolkit

**Purpose:** Local tooling for **authorized security testing** on a game you are helping patch. Use only in the beta build, on accounts the devs approved, and share findings through their disclosure channel.

This is **not** a polished public cheat. It prioritizes **logging, dry-run modes, and reproducible notes** for bug reports.

## Setup

1. Set `Config/Default.lua` → `place.expectedPlaceId` to the beta place ID (or `0` to allow any place with a warning).
2. `Config/PlaceProfile.lua` is pre-wired for PlaceId **126053292546368** (Ugc beta) from Potassium probes. See `DEV_HANDOFF.md` for net ids.
3. Load from disk:

```lua
getgenv().AUDIT_ROOT = "AuditScript"
loadstring(readfile("AuditScript/init.lua"))()
```

Or copy `AuditScript/` into your executor workspace and point `AUDIT_ROOT` at it.

**Loadstring (GitHub auto-update):**

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/aguy55409-commits/AuditScript-UGC/main/entry.lua?nocache=" .. tostring(os.time()) .. "_" .. tostring(math.random(1, 1e9))))()
```

Repo: **https://github.com/aguy55409-commits/AuditScript-UGC**

**Potassium deploy (private):** run `python tools/bundle_for_potassium.py`, then execute the generated `tools/args_deploy_audit.json` via your Potassium MCP helper.

## What to report to devs

For each finding, capture:

| Field | Example |
|--------|---------|
| Issue | Server accepts hit without line-of-sight |
| Steps | Enable Combat → Silent hit probe, fire at target behind wall |
| Client proof | `AuditReport` log line / screenshot with audit overlay |
| Severity | High if server trusts client ray only |
| Suggested fix | Server-side LOS + latency-compensated hit validation |

Use **Report** tab → **Copy session summary** before closing Roblox.

## Module map

| Module | Audit use |
|--------|-----------|
| `Features/ThirdPerson.lua` | Force third person to observe replication |
| `Features/AuditEsp.lua` | What the client can draw (skeleton, head dot) — documents info leak |
| `Features/TracerAudit.lua` | Visualize shot origin/direction when wired in `PlaceProfile` |
| `Features/SkinAudit.lua` | Log cosmetic / appearance replication |
| `Features/RemoteLogger.lua` | Log `RemoteEvent`/`RemoteFunction` fires (filter in config) |
| `Features/CombatAudit.lua` | Visible check, aim metrics, trigger dry-run, spin probe |
| `Core/TeamUtil.lua` | Team check for test targets |

## Implementing game-specific hooks

Edit `Config/PlaceProfile.lua`:

- `getTeam(player)` — return team name or nil
- `isEnemy(localPlayer, other)` — for team check
- `onShotFired(callback)` — connect when player shoots (for tracers)
- `fireTestShot(origin, direction)` — **only** if devs gave you a private test remote

Without these, combat probes stay in **dry-run / metrics-only** mode.