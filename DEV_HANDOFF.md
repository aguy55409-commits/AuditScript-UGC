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
# then execute tools/args_deploy_audit.json via Potassium
```

Ensure Roblox client PID in `args_deploy_audit.json` matches the connected Potassium client (`list_clients`).

## Report export

In-game: **Report → Copy session summary**. Lines are prefixed in `Core/ReportLog.lua` for pasting into your tracker.