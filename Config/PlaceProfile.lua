--[[
  UGC beta (PlaceId 126053292546368) — wired from live Potassium probes.
  PRIVATE: for authorized dev handoff only.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NetNames = require(Shared.NetNames)
local Net = require(Shared.Net)
local ClientWeaponState = require(Shared.Logic.ClientWeaponState)

local netIds = {}
for id, name in pairs(NetNames) do
    netIds[name] = id
end

local function idFor(name)
    return netIds[name]
end

local PlaceProfile = {
    gameName = "Ugc",
    placeId = 126053292546368,
    netIds = netIds,
    _teams = {},
    _disposables = {},
    _shotCallbacks = {},
    _lastFireArgs = nil,
    _lastWeaponState = nil,
    _netListeners = {},
    _predictModifiers = {},
    _lastShotArgs = nil,
    _lastSkinPayload = nil,
}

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

    local fireId = idFor("Fire")
    local pscId = idFor("PlayerStateChanged")
    local skinId = idFor("SkinAction")

    local oldEvent = Net.event
    Net.event = function(netId, ...)
        local args = { ... }
        if fireId and netId == fireId then
            PlaceProfile._lastFireArgs = args
        end
        if skinId and netId == skinId and args[1] ~= nil then
            PlaceProfile._lastSkinPayload = args[1]
        end
        if pscId and netId == pscId then
            noteTeamFromPayload(args[1])
        end
        if skinId and netId == skinId and PlaceProfile._skinTap then
            pcall(PlaceProfile._skinTap, args)
        end
        for _, listener in ipairs(PlaceProfile._netListeners) do
            pcall(listener, netId, table.unpack(args))
        end
        return oldEvent(netId, ...)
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

function PlaceProfile.onSkinAction(callback)
    PlaceProfile._installNetHooks()
    PlaceProfile._skinTap = callback
    return {
        Disconnect = function()
            if PlaceProfile._skinTap == callback then
                PlaceProfile._skinTap = nil
            end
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
    if PlaceProfile._predictHooked then
        return
    end
    PlaceProfile._predictHooked = true
    local origPredict = ClientWeaponState.predictShot
    ClientWeaponState.predictShot = function(weaponState, shotTime, flag1, look, flag2, ...)
        PlaceProfile._lastWeaponState = weaponState
        PlaceProfile._lastShotArgs = {
            shotTime = shotTime,
            flag1 = flag1,
            look = look,
            flag2 = flag2,
        }

        local workLook = look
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
                if out.noSpread then
                    weaponState.bloom = 0
                end
            end
        end

        local cam = workspace.CurrentCamera
        local savedCam = cam and cam.CFrame
        if silentPoint and cam then
            cam.CFrame = CFrame.lookAt(cam.CFrame.Position, silentPoint)
        end

        local shotResult = origPredict(weaponState, shotTime, flag1, workLook, flag2, ...)

        if savedCam and cam then
            cam.CFrame = savedCam
        end

        local audit = getgenv().BetaAudit
        if audit and audit.aimCombat and audit.config.aim and audit.config.aim.noSpread then
            audit.aimCombat:zeroSpreadState(weaponState)
            audit.aimCombat:zeroSpreadResult(shotResult)
        end

        local origin, direction, extra = shotVectorsFromState(weaponState, shotResult)
        dispatchShot(origin, direction, extra)
        return shotResult
    end
    table.insert(PlaceProfile._disposables, function()
        ClientWeaponState.predictShot = origPredict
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

function PlaceProfile.requestSkinState()
    PlaceProfile._installNetHooks()
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local skinState = remotes and remotes:FindFirstChild("SkinState")
    if skinState and skinState:IsA("RemoteFunction") then
        pcall(function()
            skinState:InvokeServer("sync")
        end)
        pcall(function()
            skinState:InvokeServer()
        end)
    elseif skinState and skinState:IsA("RemoteEvent") then
        pcall(function()
            skinState:FireServer("sync")
        end)
    end
    local netId = idFor("SkinState")
    if netId then
        pcall(function()
            Net.event(netId, { sync = true })
        end)
    end
end

function PlaceProfile.equipSkin(skinId)
    PlaceProfile._installNetHooks()
    local skinNet = idFor("SkinAction")
    if not skinId or skinId == "" then
        return false
    end
    local template = PlaceProfile._lastSkinPayload
    local payload
    if type(template) == "table" then
        if table.clone then
            payload = table.clone(template)
        else
            payload = {}
            for k, v in pairs(template) do
                payload[k] = v
            end
        end
    else
        payload = {}
    end
    payload.skinId = skinId
    payload.SkinId = skinId
    payload.id = skinId
    payload.Id = skinId
    if payload.action == nil and payload.op == nil then
        payload.action = "equip"
    end

    local okNet = false
    if skinNet then
        okNet = pcall(function()
            Net.event(skinNet, payload)
        end)
    end
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local skinRemote = remotes and remotes:FindFirstChild("SkinAction")
    if skinRemote then
        pcall(function()
            if skinRemote:IsA("RemoteEvent") then
                skinRemote:FireServer(payload)
            elseif skinRemote:IsA("RemoteFunction") then
                skinRemote:InvokeServer(payload)
            end
        end)
    end
    return okNet or skinRemote ~= nil
end

function PlaceProfile.fireWeaponAt(worldPos)
    PlaceProfile.ensureWeaponHooks()
    local CWS = ClientWeaponState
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
    for i = #PlaceProfile._disposables, 1, -1 do
        pcall(PlaceProfile._disposables[i])
    end
    PlaceProfile._disposables = {}
    PlaceProfile._shotCallbacks = {}
end

return PlaceProfile