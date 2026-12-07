# Place-specific audit config

`init.lua` calls `PlaceRouter.resolve(game.PlaceId)` and loads:

| File | Role |
|------|------|
| `Config/Profiles/<Game>.lua` | Combat APIs, remotes, teams |
| `Config/Places/<Game>.lua` | Default config overrides for that place |

## Add a new game

1. Copy `Config/Profiles/Generic.lua` → `Config/Profiles/YourGame.lua` and wire probes.
2. Copy `Config/Places/Generic.lua` → `Config/Places/YourGame.lua` with toggles/place name.
3. Register in `Config/PlaceRouter.lua`:

```lua
[YOUR_PLACE_ID] = {
    key = "yourgame",
    label = "Your game name",
    profileModule = "Config/Profiles/YourGame.lua",
    configModule = "Config/Places/YourGame.lua",
},
```

4. Add the new files to `tools/bundle_for_potassium.py` `REL_FILES`.

Registered (same `Profiles/Ugc.lua`):

| PlaceId | Route key | Config |
|---------|-----------|--------|
| **134649509355224** | `ugc` (live — probed from your client) | `Places/Ugc.lua` |
| **126053292546368** | `ugc_beta` | `Places/UgcBeta.lua` |