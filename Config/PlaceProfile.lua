--[[
  UGC beta (PlaceId 126053292546368) — wired from live Potassium probes.
  PRIVATE: for authorized dev handoff only.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
    _lastShotDirection = nil,
    _hookUtil = nil,
    _inNetEvent = false,
    _netHooked = nil,
}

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
    if not PlaceProfile._netIds then
        local ids = {}
        for id, name in pairs(gameModules().NetNames) do
            ids[name] = id
        end
        PlaceProfile._netIds = ids
        PlaceProfile.netIds = ids
    end
    if PlaceProfile._fireNetId == nil then
        PlaceProfile._fireNetId = PlaceProfile._netIds.Fire
        PlaceProfile._shotFxNetId = PlaceProfile._netIds.ShotFx
    end
    return PlaceProfile._netIds
end

local function idFor(name)
    return ensureNetIds()[name]
end

local function netIdEqual(a, b)
    if a == nil or b == nil then
        return false
    end
    return tostring(a) == tostring(b)
end

function PlaceProfile.setHookUtil(module)
    PlaceProfile._hookUtil = module
end

function PlaceProfile.setAimUtil(module)
    PlaceProfile._aimUtil = module
end

function PlaceProfile.gameModules()
    return gameModules()
end

function PlaceProfile.getWeaponState()
    if PlaceProfile._lastWeaponState then
        return PlaceProfile._lastWeaponState
    end
    if not getgc then
        return nil
    end
    for _, v in ipairs(getgc(true)) do
        if type(v) == "table" and rawget(v, "bloom") ~= nil and rawget(v, "localSeq") ~= nil then
            PlaceProfile._lastWeaponState = v
            return v
        end
    end
    return nil
end

function PlaceProfile.forceRestoreGameHooks()
    local g = getgenv()
    pcall(function()
        local shared = ReplicatedStorage:FindFirstChild("Shared")
        if not shared then
            return
        end
        local net = auditRequire(shared.Net)
        local cws = auditRequire(shared.Logic.ClientWeaponState)
        local o = g.AUDIT_ORIG
        if type(o) == "table" then
            if type(o.netEvent) == "function" then
                net.event = o.netEvent
            end
            if type(o.predictShot) == "function" then
                cws.predictShot = o.predictShot
            end
        end
    end)
    g.AUDIT_ORIG = nil
    PlaceProfile._predictHooked = nil
    PlaceProfile._netHooked = nil
end

local function captureAuditOrig()
    local g = getgenv()
    g.AUDIT_ORIG = g.AUDIT_ORIG or {}
    local cws = gameModules().ClientWeaponState
    if type(g.AUDIT_ORIG.predictShot) ~= "function" then
        g.AUDIT_ORIG.predictShot = cws.predictShot
    elseif cws.predictShot ~= g.AUDIT_ORIG.predictShot then
        cws.predictShot = g.AUDIT_ORIG.predictShot
    end
    return g.AUDIT_ORIG
end

local function captureAuditOrigNetEvent()
    local g = getgenv()
    g.AUDIT_ORIG = g.AUDIT_ORIG or {}
    local net = gameModules().Net
    if type(g.AUDIT_ORIG.netEvent) ~= "function" then
        g.AUDIT_ORIG.netEvent = net.event
    elseif net.event ~= g.AUDIT_ORIG.netEvent then
        net.event = g.AUDIT_ORIG.netEvent
    end
    return g.AUDIT_ORIG.netEvent
end

local function combatFirePatchOn()
    local audit = getgenv().BetaAudit
    local cfg = audit and audit.config and audit.config.aim
    if not cfg then
        return false
    end
    return cfg.wallbang == true or cfg.silentAim == true
end

local function patchFirePayload(args)
    local audit = getgenv().BetaAudit
    if not audit then
        return
    end
    local profile = audit.placeProfile
    for i = 1, #args do
        if type(args[i]) ~= "table" then
            continue
        end
        local payload = args[i]
        local wctx = profile and profile._pendingWallbang
        local wb = audit.wallbang
        if wctx and wctx.hit and wb and wb.prepareServerFire then
            payload = wb:prepareServerFire(payload) or payload
        else
            local sa = audit.silentAim
            if sa and sa.prepareServerFire then
                payload = sa:prepareServerFire(payload) or payload
            end
        end
        args[i] = payload
    end
end

local function netHookNeeded()
    if combatFirePatchOn() then
        return true
    end
    for _, listener in ipairs(PlaceProfile._netListeners) do
        if listener then
            return true
        end
    end
    return false
end

function PlaceProfile.releaseNetEventHook()
    if not PlaceProfile._netHooked then
        return
    end
    pcall(function()
        local net = gameModules().Net
        local g = getgenv()
        local o = g.AUDIT_ORIG
        if type(o) == "table" and type(o.netEvent) == "function" then
            net.event = o.netEvent
        end
    end)
    PlaceProfile._netHooked = nil
    PlaceProfile._inNetEvent = false
end

function PlaceProfile.ensureNetEventHook()
    if PlaceProfile._netHooked then
        return
    end
    if not netHookNeeded() then
        return
    end
    ensureNetIds()
    local trueNetEvent = captureAuditOrigNetEvent()
    if type(trueNetEvent) ~= "function" then
        return
    end
    local fireId = PlaceProfile._fireNetId
    local Net = gameModules().Net
    local _, restoreEvent = hookReplace(Net, "event", trueNetEvent, function(oldEvent, netId, ...)
        if PlaceProfile._inNetEvent then
            return oldEvent(netId, ...)
        end
        PlaceProfile._inNetEvent = true
        local args = { ... }
        if netIdEqual(netId, fireId) then
            if combatFirePatchOn() then
                patchFirePayload(args)
            end
            PlaceProfile._lastFireArgs = args
            PlaceProfile._pendingWallbang = nil
            PlaceProfile._pendingSilentAim = nil
        end
        for _, listener in ipairs(PlaceProfile._netListeners) do
            pcall(listener, netId, table.unpack(args))
        end
        local ok, result = pcall(function()
            return oldEvent(netId, table.unpack(args))
        end)
        PlaceProfile._inNetEvent = false
        if ok then
            return result
        end
        warn("[Audit] Net.event forward failed:", result)
        return nil
    end)
    if restoreEvent then
        PlaceProfile._netHooked = true
        table.insert(PlaceProfile._disposables, function()
            if PlaceProfile._netHooked then
                PlaceProfile.releaseNetEventHook()
            end
        end)
    end
end

function PlaceProfile.syncNetEventHook()
    if netHookNeeded() then
        PlaceProfile.ensureNetEventHook()
    else
        PlaceProfile.releaseNetEventHook()
    end
end

local function hookReplace(owner, key, trueOrig, handler)
    if type(trueOrig) ~= "function" then
        return nil, nil
    end
    owner[key] = function(...)
        return handler(trueOrig, ...)
    end
    return trueOrig, function()
        owner[key] = trueOrig
    end
end

local function dispatchShot(origin, direction, extra)
    if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
        return
    end
    if direction.Magnitude < 1e-4 then
        return
    end
    if PlaceProfile._dispatchingShot then
        return
    end
    PlaceProfile._dispatchingShot = true
    for _, cb in ipairs(PlaceProfile._shotCallbacks) do
        pcall(cb, origin, direction, extra)
    end
    PlaceProfile._dispatchingShot = false
end

local function queueDispatchShot(origin, direction, extra)
    task.defer(function()
        pcall(dispatchShot, origin, direction, extra)
    end)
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

function PlaceProfile._installNetHooks()
    ensureNetIds()
end

function PlaceProfile.fireNetId()
    ensureNetIds()
    return PlaceProfile._fireNetId
end

function PlaceProfile.shotFxNetId()
    ensureNetIds()
    return PlaceProfile._shotFxNetId
end

function PlaceProfile.netIdEqual(a, b)
    return netIdEqual(a, b)
end

function PlaceProfile.addNetEventListener(callback)
    table.insert(PlaceProfile._netListeners, callback)
    PlaceProfile.syncNetEventHook()
    local idx = #PlaceProfile._netListeners
    return {
        Disconnect = function()
            PlaceProfile._netListeners[idx] = nil
            PlaceProfile.syncNetEventHook()
        end,
    }
end

function PlaceProfile.vectorsFromShotPayload(payload)
    if type(payload) ~= "table" then
        return nil, nil
    end
    local cam = workspace.CurrentCamera
    local origin = payload.origin or payload.from or payload.start or payload.muzzle
    local direction = payload.direction or payload.dir or payload.velocity
    local endPos = payload["end"] or payload.hitPos or payload.hit or payload.position
    if typeof(endPos) == "Vector3" and typeof(origin) == "Vector3" then
        direction = endPos - origin
    end
    if typeof(origin) ~= "Vector3" and cam then
        origin = cam.CFrame.Position
    end
    if typeof(direction) ~= "Vector3" then
        if typeof(payload.aimDir) == "Vector3" then
            direction = payload.aimDir
        elseif type(payload.x) == "number" then
            direction = Vector3.new(payload.x, payload.y or 0, payload.z or 0)
        elseif type(payload.lookX) == "number" then
            direction = Vector3.new(payload.lookX, payload.lookY or 0, payload.lookZ or 0)
        elseif cam then
            direction = cam.CFrame.LookVector
        end
    end
    if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" then
        return origin, direction
    end
    return nil, nil
end

function PlaceProfile.vectorsFromFireArgs(...)
    local n = select("#", ...)
    for i = 1, n do
        local arg = select(i, ...)
        if type(arg) == "table" then
            local o, d = PlaceProfile.vectorsFromShotPayload(arg)
            if o and d then
                return o, d, arg
            end
        end
    end
    local cam = workspace.CurrentCamera
    if cam then
        return cam.CFrame.Position, cam.CFrame.LookVector, nil
    end
    return nil, nil, nil
end

local function directionFromLook(look)
    if type(look) ~= "table" then
        return nil
    end
    local d = look.direction or look.dir or look.forward or look.look
    if typeof(d) == "Vector3" then
        return d
    end
    if type(look.x) == "number" then
        return Vector3.new(look.x, look.y or 0, look.z or 0)
    end
    return nil
end

local function shotVectorsFromState(_weaponState, shotResult)
    local cam = workspace.CurrentCamera
    local audit = getgenv().BetaAudit
    local origin = cam and cam.CFrame.Position or Vector3.zero
    local util = audit and audit.viewmodelUtil
    if util and util.muzzlePosition and cam then
        local muzzle = util.muzzlePosition(cam)
        if typeof(muzzle) == "Vector3" then
            origin = muzzle
        end
    end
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
    ensureNetIds()
    if PlaceProfile._predictHooked then
        return
    end
    local origs = captureAuditOrig()
    local ClientWeaponState = gameModules().ClientWeaponState
    local truePredict = origs.predictShot
    if type(truePredict) ~= "function" then
        warn("[Audit] ClientWeaponState.predictShot missing")
        return
    end

    local _, restorePredict = hookReplace(ClientWeaponState, "predictShot", truePredict, function(
        origPredict,
        weaponState,
        shotTime,
        flag1,
        look,
        flag2,
        ...
    )
        if PlaceProfile._inPredictShot then
            return origPredict(weaponState, shotTime, flag1, look, flag2, ...)
        end
        PlaceProfile._inPredictShot = true
        local extraArgs = table.pack(...)
        PlaceProfile._lastWeaponState = weaponState
        PlaceProfile._lastShotArgs = {
            shotTime = shotTime,
            flag1 = flag1,
            look = look,
            flag2 = flag2,
        }

        local audit = getgenv().BetaAudit
        local ns = audit and audit.noSpreadHook
        if ns and ns.zeroWeaponBloom and audit.config and audit.config.aim and audit.config.aim.noSpread then
            pcall(ns.zeroWeaponBloom, weaponState)
        end

        local workLook = look
        pcall(function()
            for _, mod in ipairs(PlaceProfile._predictModifiers) do
                local out = mod(weaponState, shotTime, flag1, workLook, flag2)
                if type(out) == "table" and out.look ~= nil then
                    workLook = out.look
                end
            end
        end)

        local okShot, shotOut = pcall(function()
            return origPredict(
                weaponState,
                shotTime,
                flag1,
                workLook,
                flag2,
                table.unpack(extraArgs, 1, extraArgs.n)
            )
        end)
        PlaceProfile._inPredictShot = false
        if not okShot then
            local now = os.clock()
            if now - (PlaceProfile._lastPredictWarn or 0) > 2 then
                PlaceProfile._lastPredictWarn = now
                warn("[Audit] predictShot forward failed:", shotOut)
            end
            return origPredict(
                weaponState,
                shotTime,
                flag1,
                look,
                flag2,
                table.unpack(extraArgs, 1, extraArgs.n)
            )
        end
        local shotResult = shotOut
        if audit and audit.config and audit.config.aim and audit.config.aim.noSpread then
            pcall(function()
                if ns and ns.zeroWeaponBloom then
                    ns.zeroWeaponBloom(weaponState)
                end
                if type(shotResult) == "table" and shotResult.bloom ~= nil then
                    shotResult.bloom = 0
                end
            end)
        end
        pcall(function()
            local origin, direction, extra = shotVectorsFromState(weaponState, shotResult)
            queueDispatchShot(origin, direction, extra)
        end)
        return shotResult
    end)
    if restorePredict then
        PlaceProfile._predictHooked = true
        table.insert(PlaceProfile._disposables, function()
            restorePredict()
            PlaceProfile._predictHooked = nil
        end)
    else
        warn("[Audit] predictShot hook failed — shot callbacks disabled")
    end
end

local function hasLookFields(look)
    if type(look) ~= "table" then
        return false
    end
    for _ in pairs(look) do
        return true
    end
    return false
end

function PlaceProfile.invokePredictShot()
    if PlaceProfile._inPredictShot then
        return false
    end
    PlaceProfile.ensureWeaponHooks()
    local CWS = gameModules().ClientWeaponState
    if type(CWS.predictShot) ~= "function" then
        return false
    end
    local ws = PlaceProfile.getWeaponState()
    if not ws then
        return false
    end
    local audit = getgenv().BetaAudit
    local fr = audit and audit.fireRateHook
    if fr and fr.zeroWeaponFireTimers then
        fr.zeroWeaponFireTimers(ws)
    end
    local shotTime = workspace:GetServerTimeNow()
    if type(CWS.wantsShot) == "function" then
        local ok, result = pcall(CWS.wantsShot, ws, shotTime)
        if ok and result ~= false then
            return true
        end
    end
    local template = PlaceProfile._lastShotArgs
    local cam = workspace.CurrentCamera
    local aimUtil = PlaceProfile._aimUtil
    local attempts = {}
    local silent = audit and audit.silentAim
    local _, silentPos = silent and silent.pickTarget and silent:pickTarget() or nil
    if aimUtil and cam then
        local baseLook = template and template.look
        local look
        if typeof(silentPos) == "Vector3" and aimUtil.lookAtPosition then
            look = aimUtil.lookAtPosition(cam, silentPos, baseLook, audit)
        else
            look = aimUtil.syncLookToCamera(cam, baseLook, audit)
        end
        if template then
            table.insert(attempts, function()
                return CWS.predictShot(ws, shotTime, template.flag1, look, template.flag2)
            end)
        end
        table.insert(attempts, function()
            return CWS.predictShot(ws, shotTime, look)
        end)
    end
    table.insert(attempts, function()
        return CWS.predictShot(ws, shotTime)
    end)
    table.insert(attempts, function()
        return CWS.predictShot(ws)
    end)
    for _, attempt in ipairs(attempts) do
        local ok = pcall(attempt)
        if ok then
            return true
        end
    end
    return false
end

function PlaceProfile.fireAt(worldPos)
    if typeof(worldPos) ~= "Vector3" then
        return false
    end
    if PlaceProfile._inPredictShot then
        return false
    end
    local template = PlaceProfile._lastShotArgs
    if not template or not hasLookFields(template.look) then
        return false
    end
    PlaceProfile.ensureWeaponHooks()
    local CWS = gameModules().ClientWeaponState
    local ws = PlaceProfile.getWeaponState()
    if not ws then
        return false
    end
    local cam = workspace.CurrentCamera
    if not cam then
        return false
    end
    local audit = getgenv().BetaAudit
    local aimUtil = PlaceProfile._aimUtil
    local look
    if table.clone then
        look = table.clone(template.look)
    else
        look = {}
        for k, v in pairs(template.look) do
            look[k] = v
        end
    end
    if aimUtil and aimUtil.patchLookAt then
        aimUtil.patchLookAt(cam, worldPos, look, audit)
    elseif aimUtil and aimUtil.lookAtPosition then
        look = aimUtil.lookAtPosition(cam, worldPos, look, audit)
    end
    local shotTime = workspace:GetServerTimeNow()
    local ok, err = pcall(function()
        CWS.predictShot(ws, shotTime, template.flag1, look, template.flag2)
    end)
    if not ok then
        local now = os.clock()
        if now - (PlaceProfile._lastFireAtWarn or 0) > 2 then
            PlaceProfile._lastFireAtWarn = now
            warn("[Audit] fireAt failed:", err)
        end
    end
    return ok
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

--- Replicate a client fire envelope (dev-approved testing). Prefer copying last live Fire args.
function PlaceProfile.fireTestShot(origin, direction)
    ensureNetIds()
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
    for i = #PlaceProfile._disposables, 1, -1 do
        pcall(PlaceProfile._disposables[i])
    end
    PlaceProfile._disposables = {}
    PlaceProfile._shotCallbacks = {}
    PlaceProfile._predictModifiers = {}
    PlaceProfile._inPredictShot = false
    PlaceProfile._dispatchingShot = false
    PlaceProfile.releaseNetEventHook()
    PlaceProfile.forceRestoreGameHooks()
end

return PlaceProfile