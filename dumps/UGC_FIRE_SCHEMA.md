# UGC Fire net payload (from Potassium decompile)

Source: `ReplicatedStorage.Shared.Logic.ShotValidation` (PlaceId `126053292546368`).

## Required fields (`validPayload`)

| Field | Type |
|-------|------|
| `weaponId` | string |
| `origin` | Vector3 (finite) |
| `aimDir` | Vector3 unit (±0.01) |
| `shotTime` | number |
| `seq` | integer > 0 |

## Optional

| Field | Type |
|-------|------|
| `alt` | boolean |
| `aiming` | boolean |
| `moveSpeed` | number ≥ 0 |
| `grounded` | boolean |

## Server `check` rejects

- `origin` farther than `maxOriginError` from server `eyePosition` (default **7** studs)
- `aimDir` not unit length
- bad `seq`, rate, lockout, phase, weapon mismatch

## Implication for wallbang

Server hitscan uses **origin + aimDir**, not client `hitPos` / victim ids. Audit wallbang patches **`aimDir`** (and keeps **`origin`** within tolerance) toward pierce target from client ray.

Weapon `penetration` in `WeaponConfig` controls legitimate wall penetration on the server; arbitrary angles through thick cover may still fail server simulation.