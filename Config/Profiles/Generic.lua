--[[ Minimal place profile for unregistered games (no Shared.Net combat wiring). ]]

local PlaceProfile = {
    gameName = "Generic",
    placeId = 0,
    netIds = {},
    _disposables = {},
    _shotCallbacks = {},
    _predictModifiers = {},
}

function PlaceProfile.setHookUtil(_module) end

function PlaceProfile.setAimUtil(_module) end

function PlaceProfile.gameModules()
    return nil
end

function PlaceProfile.getTeam(player)
    return player and player.Team
end

function PlaceProfile.isEnemy(localPlayer, other)
    if not localPlayer or not other or other == localPlayer then
        return false
    end
    local lt, ot = localPlayer.Team, other.Team
    if not lt or not ot then
        return true
    end
    return lt ~= ot
end

function PlaceProfile.forceRestoreGameHooks() end

function PlaceProfile.dispose()
    PlaceProfile._shotCallbacks = {}
    PlaceProfile._predictModifiers = {}
end

function PlaceProfile.ensureWeaponHooks() end

function PlaceProfile.syncNetEventHook() end

function PlaceProfile.patchFirePayload() end

function PlaceProfile.getWeaponState()
    return nil
end

function PlaceProfile.connectServerShotFx(_callback)
    return { Disconnect = function() end }
end

return PlaceProfile