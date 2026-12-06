# Developer handoff — UGC beta combat audit

**Confidential.** This tree is for your studio only; do not ship publicly.

## Target

| Field | Value |
|--------|--------|
| PlaceId | `126053292546368` |
| `game.Name` | `Ugc` |
| Weapon client model | `ReplicatedStorage.Shared.Logic.ClientWeaponState` |
| Presentation | `Shared.Logic.WeaponPresentation` |
| Networking | `Shared.Net` + numeric `Shared.NetNames` |

## Combat-related `NetNames` (reliable)

| Id | Name |
|----|------|
| 4 | BeamTrigger |
| 39 | BlockHit |
| 59 | **Fire** |
| 60 | Melee |
| 61 | Reload |
| 62 | EquipSlot |
| 64 | HitConfirm |
| 65 | ShotFx |
| 66 | DamageIndicator |

## Unreliable net names

| Id | Name |
|----|------|
| 4 | Look |

## How the audit toolkit hooks (for repro steps)

1. **Tracers** — wraps `ClientWeaponState.predictShot`; draws client origin/direction (camera fallback if return table has no vectors).
2. **Fire envelope capture** — taps `Net.event` when id = `NetNames.Fire` (59); `PlaceProfile.fireTestShot` clones the last payload for silent-hit PoC.
3. **Skin** — `Remotes.SkinState` client events + outbound tap on `Net.event` for `SkinAction`.
4. **Team check** — `Player.Team`, player attributes, optional cache from `PlayerStateChanged` payloads.

## Suggested server review questions

- Does **Fire** validate origin/direction against server kinematics and latency-compensated history?
- Are **HitConfirm** / damage granted when **Look** (unreliable) or client camera diverges from replicated pose?
- Is **ShotFx** purely cosmetic or trusted for hits?
- Does **SkinAction** trust client-owned cosmetic ids without ownership checks?

## Deploy via Potassium (local)

```powershell
python tools/bundle_for_potassium.py
python tools/potassium_call.py list_clients
python tools/potassium_call.py execute_script tools/args_deploy_audit.json
```

Set `pid` in `tools/args_deploy_audit.json` to the connected client from `list_clients`.

## Script dump (UGC combat reverse)

With Roblox in the UGC place and Potassium attached:

```powershell
python tools/potassium_run.py dump_ugc_combat.json 45000
python tools/potassium_run.py pull_ugc_dump.json 20000 > dumps/potassium_pull_console.txt
```

Decompiled modules land in the executor workspace under `UGCDump/` (237 `Shared` modules). Fire payload shape is documented in `dumps/UGC_FIRE_SCHEMA.md` (`aimDir` + `origin`, not hit positions).

## Report export

In-game: **Report → Copy session summary**. Lines are prefixed in `Core/ReportLog.lua` for pasting into your tracker.