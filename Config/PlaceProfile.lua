--[[
  UGC beta (PlaceId 126053292546368) — wired from live Potassium probes.
  PRIVATE: for authorized dev handoff only.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function auditRequire(moduleScript)
    local req = (getgenv and getgenv().AUDIT_REQUIRE)
        or require
        or (getrenv and getrenv().require)
    if not req then
        error("[Audit] require unavailable (executor env)")
    end
    return req(moduleScript)
end

local function gameModules()
    if PlaceProfile._gameMods then
        return PlaceProfile._gameMods
    end
    local shared = ReplicatedStorage:WaitForChild("Shared", 120)
    if not shared then
        error("[Audit] ReplicatedStorage.Shared missing — be in the game place")
    end
    PlaceProfile._gameMods = {
        Shared = shared,
        NetNames = auditRequire(shared.NetNames),
        Net = auditRequire(shared.Net),
        ClientWeaponState = auditRequire(shared.Logic.ClientWeaponState),
    }
    return PlaceProfile._gameMods
end

local function ensureNetIds()
    if PlaceProfile._netIds then
        return PlaceProfile._netIds
    end
    local ids = {}
    for id, name in pairs(gameModules().NetNames) do
        ids[name] = id
    end
    PlaceProfile._netIds = ids
    PlaceProfile.netIds = ids
    return ids
end

local function idFor(name)
    return ensureNetIds()[name]
end

local PlaceProfile = {
    gameName = "Ugc",
    placeId = 126053292546368,
    netIds = {},
    _teams = {},
    _disposables = {},
    _shotCallbacks = {},
    _lastFireArgs = nil,
    _lastWeaponState = nil,
    _netListeners = {},
    _predictModifiers = {},
    _lastShotArgs = nil,
    _lastSilentPoint = nil,
    _lastShotDirection = nil,
    spreadUtil = nil,
}

function PlaceProfile.setSpreadUtil(module)
    PlaceProfile.spreadUtil = module
end

function PlaceProfile.getTeam(player)
    if not player then
        return nil
    end
    local uid = player.UserId
    if PlaceProfile._teams[uid] then
        return PlaceProfile._teams[uid]
    end
    if player.Team then
        return player.Team.Name
    end
    local attr = player:GetAttribute("Team")
        or player:GetAttribute("team")
        or player:GetAttribute("TeamId")
        or player:GetAttribute("PartyId")
    if attr ~= nil then
        return tostring(attr)
    end
    return nil
end

function PlaceProfile.isEnemy(localPlayer, other)
    if not localPlayer or not other or other == localPlayer then
        return false
    end
    local lt, ot = PlaceProfile.getTeam(localPlayer), PlaceProfile.getTeam(other)
    if lt and ot then
        return lt ~= ot
    end
    return other ~= localPlayer
end

local function noteTeamFromPayload(payload)
    if type(payload) ~= "table" then
        return
    end
    local userId = payload.userId or payload.UserId or payload.playerId or payload.PlayerId
    local team = payload.team or payload.Team or payload.teamId or payload.TeamId or payload.partyId
    if userId and team ~= nil then
        PlaceProfile._teams[userId] = tostring(team)
    end
end

function PlaceProfile._installNetHooks()
    if PlaceProfile._netHooked then
        return
    end
    PlaceProfile._netHooked = true

    local mods = gameModules()
    local Net = mods.Net
    local fireId = idFor("Fire")
    local pscId = idFor("PlayerStateChanged")
    local oldEvent = Net.event
    Net.event = function(netId, ...)
        local args = { ... }
        if fireId and netId == fireId then
            local spread = PlaceProfile.spreadUtil
            if spread then
                local cam = workspace.CurrentCamera
                local aimPt = PlaceProfile._lastSilentPoint
                if spread.configOn and spread.configOn() then
                    spread.patchFireArgs(args)
                    local shotDir = PlaceProfile._lastShotDirection
                    if shotDir and typeof(shotDir) == "Vector3" then
                        for i = 1, #args do
                            if type(args[i]) == "table" then
                                args[i].direction = shotDir
                                args[i].dir = shotDir
                            end
                        end
                    end
                end
                if aimPt and cam then
                    for i = 1, #args do
                        if type(args[i]) == "table" and spread.alignPayloadToAim then
                            args[i] = spread.alignPayloadToAim(args[i], cam, aimPt)
                        end
                    end
                end
            end
            PlaceProfile._lastFireArgs = args
        end
        if pscId and netId == pscId then
            noteTeamFromPayload(args[1])
        end
        for _, listener in ipairs(PlaceProfile._netListeners) do
            pcall(listener, netId, table.unpack(args))
        end
        return oldEvent(netId, table.unpack(args))
    end
    table.insert(PlaceProfile._disposables, function()
        Net.event = oldEvent
    end)

    local oldUnreliable = Net.unreliable
    Net.unreliable = function(netId, ...)
        return oldUnreliable(netId, ...)
    end
end

function PlaceProfile.addNetEventListener(callback)
    PlaceProfile._installNetHooks()
    table.insert(PlaceProfile._netListeners, callback)
    local idx = #PlaceProfile._netListeners
    return {
        Disconnect = function()
            PlaceProfile._netListeners[idx] = nil
        end,
    }
end

local function dispatchShot(origin, direction, extra)
    for _, cb in ipairs(PlaceProfile._shotCallbacks) do
        pcall(cb, origin, direction, extra)
    end
end

local function shotVectorsFromState(_weaponState, shotResult)
    local cam = workspace.CurrentCamera
    local origin = cam and cam.CFrame.Position or Vector3.zero
    local direction = cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1)
    if type(shotResult) == "table" then
        if shotResult.origin then
            origin = shotResult.origin
        end
        if shotResult.direction then
            direction = shotResult.direction
        elseif shotResult.dir then
            direction = shotResult.dir
        end
    end
    return origin, direction, shotResult
end

function PlaceProfile.addPredictModifier(callback)
    PlaceProfile.ensureWeaponHooks()
    table.insert(PlaceProfile._predictModifiers, callback)
    local idx = #PlaceProfile._predictModifiers
    return {
        Disconnect = function()
            PlaceProfile._predictModifiers[idx] = nil
        end,
    }
end

function PlaceProfile.ensureWeaponHooks()
    PlaceProfile._installNetHooks()
    local spread = PlaceProfile.spreadUtil
    if spread and spread.installGameHooks then
        spread.installGameHooks()
    end
    local audit = getgenv().BetaAudit
    if spread and spread.configOn and spread.configOn() and spread.startMaintenance then
        local rs = audit and audit.services and audit.services.RunService
        if rs then
            spread.startMaintenance(rs)
        end
    end
    if PlaceProfile._predictHooked then
        return
    end
    PlaceProfile._predictHooked = true
    local ClientWeaponState = gameModules().ClientWeaponState
    local origPredict = ClientWeaponState.predictShot
    local origApply = ClientWeaponState.applyServerState

    ClientWeaponState.applyServerState = function(weaponState, ...)
        local result = origApply(weaponState, ...)
        local spread = PlaceProfile.spreadUtil
        if spread and spread.configOn() then
            spread.zeroWeaponState(weaponState)
        end
        return result
    end

    ClientWeaponState.predictShot = function(weaponState, shotTime, flag1, look, flag2, ...)
        local extraArgs = table.pack(...)
        local spread = PlaceProfile.spreadUtil
        PlaceProfile._lastWeaponState = weaponState
        PlaceProfile._lastShotArgs = {
            shotTime = shotTime,
            flag1 = flag1,
            look = look,
            flag2 = flag2,
        }

        local noSpread = spread and spread.configOn()
        local cam = workspace.CurrentCamera
        if noSpread and spread then
            spread.zeroWeaponState(weaponState)
        end

        local workLook = (noSpread and spread and spread.normalizeLook(look, cam)) or look
        local silentPoint = nil
        for _, mod in ipairs(PlaceProfile._predictModifiers) do
            local out = mod(weaponState, shotTime, flag1, workLook, flag2)
            if type(out) == "table" then
                if out.look ~= nil then
                    workLook = out.look
                end
                if out.aimPoint then
                    silentPoint = out.aimPoint
                end
            end
        end

        PlaceProfile._lastSilentPoint = silentPoint
        if silentPoint and cam then
            if spread and spread.lookFromCamera then
                workLook = spread.lookFromCamera(workLook, cam, silentPoint)
            else
                local combat = getgenv().BetaAudit and getgenv().BetaAudit.aimCombat
                if combat and combat.aimLookTable then
                    workLook = combat.aimLookTable(workLook, silentPoint, cam.CFrame.Position)
                end
            end
            if spread then
                spread.zeroWeaponState(weaponState)
            end
        elseif noSpread and spread then
            workLook = spread.lookFromCamera(workLook, cam, nil)
            spread.zeroWeaponState(weaponState)
        end

        local function fireOnce()
            return origPredict(
                weaponState,
                shotTime,
                flag1,
                workLook,
                flag2,
                table.unpack(extraArgs, 1, extraArgs.n)
            )
        end

        local shotResult
        if noSpread and spread and spread.runShieldedShot then
            shotResult = spread.runShieldedShot(fireOnce)
        elseif (noSpread or silentPoint) and spread then
            shotResult = spread.freezeMovement(fireOnce)
        else
            shotResult = fireOnce()
        end

        if cam and type(shotResult) == "table" and spread then
            if noSpread or silentPoint then
                spread.clampShotResult(shotResult, cam, silentPoint)
            end
            if noSpread then
                spread.zeroWeaponState(weaponState)
                spread.zeroShotResult(shotResult)
                if typeof(shotResult.direction) == "Vector3" then
                    PlaceProfile._lastShotDirection = shotResult.direction
                elseif typeof(shotResult.dir) == "Vector3" then
                    PlaceProfile._lastShotDirection = shotResult.dir
                end
            end
        elseif silentPoint and cam and type(shotResult) == "table" then
            local lv = (silentPoint - cam.CFrame.Position).Unit
            shotResult.direction = lv
            shotResult.dir = lv
        end

        PlaceProfile._lastSilentPoint = nil
        task.defer(function()
            PlaceProfile._lastShotDirection = nil
        end)
        local origin, direction, extra = shotVectorsFromState(weaponState, shotResult)
        dispatchShot(origin, direction, extra)
        return shotResult
    end
    table.insert(PlaceProfile._disposables, function()
        ClientWeaponState.predictShot = origPredict
        ClientWeaponState.applyServerState = origApply
        PlaceProfile._predictHooked = nil
    end)
end

function PlaceProfile.onShotFired(callback)
    PlaceProfile.ensureWeaponHooks()
    table.insert(PlaceProfile._shotCallbacks, callback)

    local idx = #PlaceProfile._shotCallbacks
    return {
        Disconnect = function()
            PlaceProfile._shotCallbacks[idx] = nil
        end,
    }
end

function PlaceProfile.fireWeaponAt(worldPos)
    PlaceProfile.ensureWeaponHooks()
    local CWS = gameModules().ClientWeaponState
    local ws = PlaceProfile._lastWeaponState
    if not ws then
        return false
    end
    local cam = workspace.CurrentCamera
    if not cam then
        return false
    end
    local origin = cam.CFrame.Position
    local template = PlaceProfile._lastShotArgs
    local shotTime = workspace:GetServerTimeNow()
    local flag1 = template and template.flag1 or false
    local flag2 = template and template.flag2 or false
    local look = template and template.look or {}
    local AimCombat = nil
    pcall(function()
        AimCombat = getgenv().BetaAudit and getgenv().BetaAudit.aimCombat
    end)
    if AimCombat and AimCombat.aimLookTable then
        look = AimCombat.aimLookTable(look, worldPos, origin)
    else
        local dir = (worldPos - origin).Unit
        look = { x = dir.X, y = dir.Y, z = dir.Z }
    end

    for _, mod in ipairs(PlaceProfile._predictModifiers) do
        local out = mod(ws, shotTime, flag1, look, flag2)
        if type(out) == "table" and out.look then
            look = out.look
        end
    end

    local ok = pcall(function()
        CWS.predictShot(ws, shotTime, flag1, look, flag2)
    end)
    return ok
end

--- Replicate a client fire envelope (dev-approved testing). Prefer copying last live Fire args.
function PlaceProfile.fireTestShot(origin, direction)
    PlaceProfile._installNetHooks()
    local fireId = idFor("Fire")
    if not fireId then
        return false
    end

    local ClientWeaponState = gameModules().ClientWeaponState
    local Net = gameModules().Net
    if PlaceProfile._lastWeaponState and ClientWeaponState.predictShot then
        local ok = pcall(function()
            local cam = workspace.CurrentCamera
            if cam then
                local look = CFrame.lookAt(origin, origin + direction)
                cam.CFrame = look
            end
            ClientWeaponState.predictShot(PlaceProfile._lastWeaponState)
        end)
        if ok then
            return true
        end
    end

    local template = PlaceProfile._lastFireArgs and PlaceProfile._lastFireArgs[1]
    local payload
    if type(template) == "table" then
        payload = table.clone(template)
        payload.origin = origin
        if payload.direction ~= nil then
            payload.direction = direction
        elseif payload.dir ~= nil then
            payload.dir = direction
        end
    else
        payload = { origin = origin, direction = direction }
    end

    local sent = pcall(function()
        Net.event(fireId, payload)
    end)
    return sent
end

function PlaceProfile.dispose()
    local spread = PlaceProfile.spreadUtil
    if spread and spread.stopMaintenance then
        spread.stopMaintenance()
    end
    for i = #PlaceProfile._disposables, 1, -1 do
        pcall(PlaceProfile._disposables[i])
    end
    PlaceProfile._disposables = {}
    PlaceProfile._shotCallbacks = {}
end

return PlaceProfile