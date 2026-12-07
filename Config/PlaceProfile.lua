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
    _lastReloadArgs = nil,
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
    local configFolder = shared:FindFirstChild("Config")
    local weaponConfigMod = configFolder and configFolder:FindFirstChild("WeaponConfig")
    PlaceProfile._gameMods = {
        Shared = shared,
        NetNames = auditRequire(shared.NetNames),
        Net = auditRequire(shared.Net),
        ClientWeaponState = auditRequire(shared.Logic.ClientWeaponState),
        WeaponConfig = weaponConfigMod and auditRequire(weaponConfigMod) or nil,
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

local function weaponStateReady(ws)
    if type(ws) ~= "table" then
        return false
    end
    if rawget(ws, "bloom") == nil or rawget(ws, "localSeq") == nil then
        return false
    end
    local ok, mods = pcall(gameModules)
    if not ok or not mods or not mods.ClientWeaponState then
        return rawget(ws, "equippedSlot") ~= nil
    end
    local equipped = mods.ClientWeaponState.equipped
    if type(equipped) ~= "function" then
        return rawget(ws, "equippedSlot") ~= nil
    end
    local slot = equipped(ws)
    return type(slot) == "table" and type(slot.id) == "string"
end

function PlaceProfile.refreshWeaponState()
    PlaceProfile._nextWeaponGcScan = 0
    return PlaceProfile.getWeaponState(true)
end

function PlaceProfile.getWeaponState(forceScan)
    if weaponStateReady(PlaceProfile._lastWeaponState) and not forceScan then
        return PlaceProfile._lastWeaponState
    end
    PlaceProfile._lastWeaponState = nil
    if not getgc then
        return nil
    end
    local now = os.clock()
    if not forceScan and now < (PlaceProfile._nextWeaponGcScan or 0) then
        return nil
    end
    PlaceProfile._nextWeaponGcScan = now + (forceScan and 0.35 or 2.5)
    local best, bestScore = nil, -1
    local scoreFn
    local audit = getgenv().BetaAudit
    local we = audit and audit.weaponEquip
    if we and we.weaponStateScore then
        scoreFn = we.weaponStateScore
    end
    for _, v in ipairs(getgc(true)) do
        if weaponStateReady(v) then
            local score = scoreFn and scoreFn(v) or 1
            if score > bestScore then
                bestScore = score
                best = v
            end
        end
    end
    if best then
        PlaceProfile._lastWeaponState = best
        return best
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
    return cfg and cfg.rapidFire == true
end

function PlaceProfile.requestReload()
    local shotTime = workspace:GetServerTimeNow()
    local ok = false
    pcall(function()
        local Net = gameModules().Net
        local remote = Net.event("Reload")
        if remote and remote.FireServer then
            if PlaceProfile._lastReloadArgs then
                local args = PlaceProfile._lastReloadArgs
                remote:FireServer(table.unpack(args))
                ok = true
            else
                remote:FireServer(shotTime)
                ok = true
            end
        end
    end)
    if not ok then
        pcall(function()
            local Net = gameModules().Net
            local remote = Net.event("Reload")
            remote:FireServer({ shotTime = shotTime })
        end)
    end
    local audit = getgenv().BetaAudit
    local vi = audit and audit.virtualInput
    if vi and vi.tapKey then
        pcall(vi.tapKey, Enum.KeyCode.R)
    end
    return true
end

local function patchOneFirePayload(audit, payload)
    if type(payload) ~= "table" then
        return
    end
    local util = audit.firePayloadUtil
    if util and util.looksLikePayload and not util.looksLikePayload(payload) then
        return
    end
    local cfg = audit.config and audit.config.aim
    if not cfg or cfg.rapidFire ~= true then
        return
    end
    local we = audit.weaponEquip
    local pacing = audit.firePacing
    local ws = PlaceProfile._lastWeaponState
    if not we or not pacing or not we.isGunEquippedState or not we.isGunEquippedState(ws) then
        return
    end
    if pacing.alignOutboundPayload then
        pacing.alignOutboundPayload(payload, ws)
    end
end

function PlaceProfile.patchFirePayload(args)
    local audit = getgenv().BetaAudit
    if not audit or not combatFirePatchOn() or type(args) ~= "table" then
        return
    end
    local util = audit.firePayloadUtil
    local payloads = util and util.collectFromArgs and util.collectFromArgs(args) or nil
    if payloads and #payloads > 0 then
        for _, payload in ipairs(payloads) do
            patchOneFirePayload(audit, payload)
        end
        return
    end
    for i = 1, #args do
        patchOneFirePayload(audit, args[i])
    end
end

local function syncCombatRemotes()
    local audit = getgenv().BetaAudit
    local cr = audit and audit.combatRemotes
    if cr and cr.sync then
        cr.sync()
    end
end

function PlaceProfile.releaseNetEventHook()
    local audit = getgenv().BetaAudit
    local cr = audit and audit.combatRemotes
    if cr and cr.uninstall then
        cr.uninstall()
    end
    PlaceProfile._netHooked = nil
end

function PlaceProfile.ensureNetEventHook()
    syncCombatRemotes()
    local cr = getgenv().BetaAudit and getgenv().BetaAudit.combatRemotes
    PlaceProfile._netHooked = cr and cr._restores and #cr._restores > 0
end

function PlaceProfile.syncNetEventHook()
    syncCombatRemotes()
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
    local audit = getgenv().BetaAudit
    local cr = audit and audit.combatRemotes
    if cr and cr.addFireListener then
        ensureNetIds()
        local fireId = PlaceProfile._fireNetId
        return cr.addFireListener(function(args)
            pcall(callback, fireId, table.unpack(args))
        end)
    end
    return { Disconnect = function() end }
end

function PlaceProfile.connectServerShotFx(callback)
    if type(callback) ~= "function" then
        return { Disconnect = function() end }
    end
    ensureNetIds()
    local conns = {}
    local function bindName(name)
        local id = idFor(name)
        if id == nil then
            return
        end
        local ok, remote = pcall(function()
            return gameModules().Net.event(id)
        end)
        if not ok or not remote then
            return
        end
        if remote.OnClientEvent and remote.OnClientEvent.Connect then
            local conn = remote.OnClientEvent:Connect(function(...)
                callback(name, ...)
            end)
            conns[#conns + 1] = conn
        end
    end
    bindName("ShotFx")
    bindName("HitConfirm")
    bindName("BeamTrigger")
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    if remotes then
        for _, child in ipairs(remotes:GetChildren()) do
            if child:IsA("RemoteEvent") and (child.Name == "ShotFx" or child.Name == "HitConfirm") then
                local conn = child.OnClientEvent:Connect(function(...)
                    callback(child.Name, ...)
                end)
                conns[#conns + 1] = conn
            end
        end
    end
    return {
        Disconnect = function()
            for _, conn in ipairs(conns) do
                pcall(function()
                    conn:Disconnect()
                end)
            end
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

    local hookUtil = PlaceProfile._hookUtil
    local predictHandler = function(origPredict, weaponState, shotTime, flag1, look, flag2, ...)
        if PlaceProfile._inPredictShot then
            return origPredict(weaponState, shotTime, flag1, look, flag2, ...)
        end
        PlaceProfile._inPredictShot = true
        local extraArgs = table.pack(...)
        PlaceProfile._lastWeaponState = weaponState
        PlaceProfile._lastShotArgs = {
            shotTime = shotTime,
            flag1 = flag1,
            weaponConfig = look,
            flag2 = flag2,
        }

        -- Modifiers refresh Fire payload context only — never replace predictShot args (arg4 is WeaponConfig).
        pcall(function()
            for _, mod in ipairs(PlaceProfile._predictModifiers) do
                mod(weaponState, shotTime, flag1, look, flag2)
            end
        end)

        local okShot, shotOut = pcall(function()
            return origPredict(
                weaponState,
                shotTime,
                flag1,
                look,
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
        pcall(function()
            local origin, direction, extra = shotVectorsFromState(weaponState, shotResult)
            queueDispatchShot(origin, direction, extra)
        end)
        return shotResult
    end

    local _, restorePredict
    if hookUtil and hookUtil.hookClosure then
        _, restorePredict = hookUtil.hookClosure(truePredict, predictHandler)
    end
    if not restorePredict then
        _, restorePredict = hookReplace(ClientWeaponState, "predictShot", truePredict, predictHandler)
    end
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

local function resolveShotContext(ws, template)
    local mods = gameModules()
    local CWS = mods.ClientWeaponState
    local equipped = CWS.equipped and CWS.equipped(ws)
    if type(equipped) ~= "table" or type(equipped.id) ~= "string" then
        return nil
    end
    local weaponConfig = template and template.weaponConfig
    if type(weaponConfig) ~= "table" or weaponConfig.id ~= equipped.id then
        weaponConfig = nil
        local wcMod = mods.WeaponConfig
        if wcMod and type(wcMod.get) == "function" then
            local okCfg, cfg = pcall(wcMod.get, equipped.id)
            if okCfg and type(cfg) == "table" then
                weaponConfig = cfg
            end
        end
    end
    local UIS = game:GetService("UserInputService")
    local altFire = template and template.flag1 == true or false
    local ads = template and template.flag2 == true
        or (UIS and UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2))
        or false
    return {
        equipped = equipped,
        weaponConfig = weaponConfig,
        altFire = altFire,
        ads = ads,
    }
end

local function fireRemoteInstance()
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local direct = remotes and remotes:FindFirstChild("Fire")
    if direct and direct:IsA("RemoteEvent") then
        return direct
    end
    local ok, remote = pcall(function()
        local Net = gameModules().Net
        local fireId = PlaceProfile._fireNetId or idFor("Fire")
        if fireId ~= nil then
            return Net.event(fireId)
        end
        return Net.event("Fire")
    end)
    if ok and remote then
        return remote
    end
    return nil
end

--[[ predictShot (state) + Remotes.Fire payload — correct arity: altFire?, WeaponConfig, ads? ]]
function PlaceProfile.emitClientFire(opts)
    opts = opts or {}
    if PlaceProfile._inPredictShot then
        return false
    end
    PlaceProfile.ensureWeaponHooks()
    local ws = PlaceProfile.getWeaponState() or PlaceProfile.refreshWeaponState()
    if not ws then
        return false
    end
    local template = PlaceProfile._lastShotArgs
    local ctx = resolveShotContext(ws, template)
    if not ctx then
        return false
    end
    local audit = getgenv().BetaAudit
    local fr = audit and audit.fireRateHook
    if fr and fr.zeroWeaponFireTimers then
        fr.zeroWeaponFireTimers(ws)
    end
    local shotTime = workspace:GetServerTimeNow()
    local CWS = gameModules().ClientWeaponState
    local okPredict, shotResult = pcall(
        CWS.predictShot,
        ws,
        shotTime,
        ctx.altFire,
        ctx.weaponConfig,
        ctx.ads
    )
    if not okPredict or type(shotResult) ~= "table" then
        local now = os.clock()
        if now - (PlaceProfile._lastFireAtWarn or 0) > 2 then
            PlaceProfile._lastFireAtWarn = now
            warn("[Audit] emitClientFire predictShot failed:", shotResult)
        end
        return false
    end
    PlaceProfile._lastWeaponState = ws
    PlaceProfile._lastShotArgs = {
        shotTime = shotTime,
        flag1 = ctx.altFire,
        weaponConfig = ctx.weaponConfig,
        flag2 = ctx.ads,
    }

    local origin, direction = shotVectorsFromState(ws, shotResult)
    local aimPos = opts.aimPos
    if typeof(aimPos) == "Vector3" and typeof(origin) == "Vector3" then
        local delta = aimPos - origin
        if delta.Magnitude > 0.05 then
            direction = delta.Unit
        end
    end
    if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
        return false
    end

    local payload
    local seed = PlaceProfile._lastFireArgs and PlaceProfile._lastFireArgs[1]
    if type(seed) == "table" and table.clone then
        payload = table.clone(seed)
    else
        payload = {}
    end
    payload.weaponId = ctx.equipped.id
    payload.origin = origin
    payload.aimDir = direction
    payload.shotTime = shotTime
    payload.seq = shotResult.seq or ws.localSeq
    if payload.alt == nil then
        payload.alt = ctx.altFire
    end
    if payload.aiming == nil then
        payload.aiming = ctx.ads
    end

    local args = { payload }
    PlaceProfile.patchFirePayload(args)
    payload = args[1]

    local remote = fireRemoteInstance()
    if not remote then
        return false
    end
    local okFire, fireErr = pcall(function()
        remote:FireServer(payload)
    end)
    if not okFire then
        local now = os.clock()
        if now - (PlaceProfile._lastFireAtWarn or 0) > 2 then
            PlaceProfile._lastFireAtWarn = now
            warn("[Audit] emitClientFire FireServer failed:", fireErr)
        end
        return false
    end
    PlaceProfile._lastFireArgs = args
    pcall(queueDispatchShot, origin, direction, shotResult)
    return true
end

function PlaceProfile.invokePredictShot()
    return PlaceProfile.emitClientFire({})
end

function PlaceProfile.fireAt(worldPos)
    if typeof(worldPos) ~= "Vector3" then
        return false
    end
    return PlaceProfile.emitClientFire({ aimPos = worldPos })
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
        local remote = Net.event("Fire")
        remote:FireServer(payload)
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