--[[
  Shared.NetNames ids discovered via Potassium probe (PlaceId 126053292546368).
  Hand to server devs when filing combat replication bugs.
]]

local function indexByName(netNamesModule)
    local byName = {}
    for id, name in pairs(netNamesModule) do
        byName[name] = id
    end
    return byName
end

return function(sharedFolder)
    local NetNames = require(sharedFolder.NetNames)
    local UnreliableNetNames = require(sharedFolder.UnreliableNetNames)
    return {
        reliable = indexByName(NetNames),
        unreliable = indexByName(UnreliableNetNames),
        modules = {
            clientWeaponState = "Shared.Logic.ClientWeaponState",
            weaponPresentation = "Shared.Logic.WeaponPresentation",
            net = "Shared.Net",
        },
        combat = {
            "Fire",
            "Melee",
            "Reload",
            "EquipSlot",
            "HitConfirm",
            "ShotFx",
            "BeamTrigger",
            "DamageIndicator",
            "Knockback",
        },
        skin = { "SkinAction", "SkinState" },
        match = { "MatchStateChanged", "PartyState", "TdmState", "ScoreboardChanged", "PlayerStateChanged" },
    }
end