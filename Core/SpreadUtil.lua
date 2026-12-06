local SpreadUtil = {}

SpreadUtil._gameHooksInstalled = false
SpreadUtil._restoreGameHooks = {}
SpreadUtil._trackedStates = {}
SpreadUtil._maintConn = nil

local SPREAD_KEYWORDS = {
    "bloom",
    "spread",
    "inaccuracy",
    "dispersion",
    "deviation",
    "accuracy",
    "penalty",
    "recoil",
    "kick",
    "punch",
    "shake",
    "sway",
    "stability",
    "drift",
}

local DIRECTION_KEYS = {
    x = true,
    y = true,
    z = true,
    lookx = true,
    looky = true,
    lookz = true,
    forward = true,
    direction = true,
    dir = true,
    aim = true,
    look = true,
}

local MOVEMENT_KEYS = {
    velocity = true,
    vel = true,
    movement = true,
    movedir = true,
    move = true,
    speed = true,
    movespeed = true,
    horizontal = true,
}

local function keyLower(key)
    return type(key) == "string" and string.lower(key) or ""
end

local function keyLooksSpread(key)
    local lk = keyLower(key)
    if lk == "" then
        return false
    end
    for _, word in ipairs(SPREAD_KEYWORDS) do
        if string.find(lk, word, 1, true) then
            return true
        end
    end
    return false
end

local function isDirectionKey(key)
    local lk = keyLower(key)
    return DIRECTION_KEYS[lk] == true
end

local function isMovementKey(key)
    local lk = keyLower(key)
    if MOVEMENT_KEYS[lk] then
        return true
    end
    return lk:find("vel", 1, true) ~= nil or lk:find("move", 1, true) ~= nil
end

function SpreadUtil.configOn()
    local audit = getgenv().BetaAudit
    return audit and audit.config and audit.config.aim and audit.config.aim.noSpread == true
end

function SpreadUtil.cloneTable(t)
    if type(t) ~= "table" then
        return {}
    end
    if table.clone then
        return table.clone(t)
    end
    local out = {}
    for k, v in pairs(t) do
        out[k] = v
    end
    return out
end

function SpreadUtil.trackState(weaponState)
    if type(weaponState) ~= "table" then
        return
    end
    SpreadUtil._trackedStates[weaponState] = true
end

function SpreadUtil.zeroTableDeep(value, depth)
    if depth > 7 then
        return value
    end
    if type(value) ~= "table" then
        return value
    end
    for k, v in pairs(value) do
        if type(v) == "number" and keyLooksSpread(k) then
            value[k] = 0
        elseif typeof(v) == "Vector3" and isMovementKey(k) then
            value[k] = Vector3.zero
        elseif type(v) == "boolean" and type(k) == "string" then
            local lk = keyLower(k)
            if lk:find("moving", 1, true) or lk == "airborne" or lk == "inair" or lk == "jump" then
                value[k] = false
            end
        elseif type(v) == "table" then
            SpreadUtil.zeroTableDeep(v, depth + 1)
        end
    end
    return value
end

function SpreadUtil.zeroWeaponState(weaponState)
    if type(weaponState) ~= "table" then
        return
    end
    SpreadUtil.trackState(weaponState)
    SpreadUtil.zeroTableDeep(weaponState, 0)
    weaponState.bloom = 0
    if weaponState.shotInBurst ~= nil then
        weaponState.shotInBurst = 0
    end
    if weaponState.localSeq ~= nil and type(weaponState.localSeq) == "number" then
        -- keep seq; do not reset
    end
    if type(weaponState.stability) == "table" then
        for k, v in pairs(weaponState.stability) do
            if type(v) == "number" then
                weaponState.stability[k] = 0
            end
        end
    elseif type(weaponState.stability) == "number" then
        weaponState.stability = 0
    end
end

function SpreadUtil.zeroShotResult(shotResult)
    if type(shotResult) ~= "table" then
        return
    end
    SpreadUtil.zeroTableDeep(shotResult, 0)
    shotResult.bloom = 0
    if type(shotResult.after) == "table" then
        SpreadUtil.zeroWeaponState(shotResult.after)
    end
end

function SpreadUtil.aimUnitVector(cam, aimPoint)
    if not cam then
        return Vector3.new(0, 0, -1)
    end
    if aimPoint then
        local delta = aimPoint - cam.CFrame.Position
        if delta.Magnitude > 0.05 then
            return delta.Unit
        end
    end
    return cam.CFrame.LookVector
end

function SpreadUtil.applyDirection(out, lv, cam)
    out.x = lv.X
    out.y = lv.Y
    out.z = lv.Z
    if out.lookX ~= nil or out.lookY ~= nil or out.lookZ ~= nil then
        out.lookX, out.lookY, out.lookZ = lv.X, lv.Y, lv.Z
    end
    if out.forward ~= nil then
        out.forward = lv
    end
    if out.direction ~= nil then
        out.direction = lv
    end
    if out.dir ~= nil then
        out.dir = lv
    end
    if out.aim ~= nil and typeof(out.aim) == "Vector3" then
        out.aim = lv
    end
    if out.look ~= nil and typeof(out.look) == "Vector3" then
        out.look = lv
    end
    if cam then
        local cf = cam.CFrame
        if out.cframe ~= nil and typeof(out.cframe) == "CFrame" then
            out.cframe = CFrame.lookAt(cf.Position, cf.Position + lv)
        end
        if out.cf ~= nil and typeof(out.cf) == "CFrame" then
            out.cf = CFrame.lookAt(cf.Position, cf.Position + lv)
        end
    end
    out.yaw = math.atan2(-lv.X, -lv.Z)
    out.pitch = math.asin(math.clamp(lv.Y, -1, 1))
end

function SpreadUtil.zeroLook(look)
    if type(look) ~= "table" then
        return look
    end
    local out = SpreadUtil.cloneTable(look)
    SpreadUtil.zeroTableDeep(out, 0)
    for k in pairs(out) do
        if isMovementKey(k) then
            if typeof(out[k]) == "Vector3" then
                out[k] = Vector3.zero
            elseif type(out[k]) == "number" then
                out[k] = 0
            elseif type(out[k]) == "boolean" then
                out[k] = false
            end
        end
    end
    if out.moving ~= nil then
        out.moving = false
    end
    if out.isMoving ~= nil then
        out.isMoving = false
    end
    return out
end

function SpreadUtil.lookFromCamera(template, cam, aimPoint)
    local lv = SpreadUtil.aimUnitVector(cam, aimPoint)
    local out = {}
    if type(template) == "table" then
        for k, v in pairs(template) do
            if not isDirectionKey(k) and not isMovementKey(k) and not keyLooksSpread(k) then
                out[k] = v
            end
        end
    end
    SpreadUtil.applyDirection(out, lv, cam)
    out.velocity = Vector3.zero
    out.vel = Vector3.zero
    out.movement = Vector3.zero
    out.speed = 0
    out.moveSpeed = 0
    out.moving = false
    out.isMoving = false
    out.airborne = false
    out.inAir = false
    return out
end

function SpreadUtil.alignLookToCamera(look, cam, aimPoint)
    return SpreadUtil.lookFromCamera(look, cam, aimPoint)
end

function SpreadUtil.normalizeLook(look, cam)
    if type(look) == "table" then
        return look
    end
    if typeof(look) == "Vector3" then
        return {
            x = look.X,
            y = look.Y,
            z = look.Z,
            forward = look,
            direction = look,
            dir = look,
        }
    end
    if typeof(look) == "CFrame" then
        local lv = look.LookVector
        return {
            x = lv.X,
            y = lv.Y,
            z = lv.Z,
            cframe = look,
            forward = lv,
            direction = lv,
        }
    end
    if cam then
        local lv = cam.CFrame.LookVector
        return { x = lv.X, y = lv.Y, z = lv.Z }
    end
    return {}
end

function SpreadUtil.discoverWeaponStates()
    if not getgc then
        return
    end
    local ok, items = pcall(getgc, true)
    if not ok or type(items) ~= "table" then
        return
    end
    for _, value in ipairs(items) do
        if type(value) == "table" and rawget(value, "bloom") ~= nil and rawget(value, "localSeq") ~= nil then
            SpreadUtil.trackState(value)
        end
    end
end

function SpreadUtil.runShieldedShot(fn)
    if not SpreadUtil.configOn() then
        return fn()
    end
    local oldRandom = math.random
    math.random = function(...)
        local argc = select("#", ...)
        if argc == 0 then
            return 0.5
        end
        return 0
    end
    local workspaceRef = workspace
    local oldRaycast = workspaceRef.Raycast
    workspaceRef.Raycast = function(origin, direction, ...)
        if typeof(direction) == "Vector3" then
            local cam = workspace.CurrentCamera
            if cam then
                local mag = direction.Magnitude
                if mag < 0.001 then
                    mag = 1024
                end
                direction = cam.CFrame.LookVector * mag
            end
        end
        return oldRaycast(origin, direction, ...)
    end
    local oldRandomNew = Random and Random.new
    if oldRandomNew then
        Random.new = function(...)
            local gen = oldRandomNew(...)
            if type(gen) == "table" then
                gen.NextNumber = function()
                    return 0.5
                end
                gen.NextInteger = function()
                    return 0
                end
            end
            return gen
        end
    end
    local ok, result = pcall(function()
        return SpreadUtil.freezeMovement(fn)
    end)
    math.random = oldRandom
    workspaceRef.Raycast = oldRaycast
    if oldRandomNew then
        Random.new = oldRandomNew
    end
    if ok then
        return result
    end
    return nil
end

function SpreadUtil.clampShotResult(shotResult, cam, aimPoint)
    if type(shotResult) ~= "table" or not cam then
        return
    end
    local lv = SpreadUtil.aimUnitVector(cam, aimPoint)
    local origin = cam.CFrame.Position
    shotResult.direction = lv
    shotResult.dir = lv
    if shotResult.origin == nil then
        shotResult.origin = origin
    end
    SpreadUtil.zeroShotResult(shotResult)
end

function SpreadUtil.freezeMovement(fn)
    local Players = game:GetService("Players")
    local char = Players.LocalPlayer and Players.LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local saved = {}
    if root then
        saved.vel = root.AssemblyLinearVelocity
        saved.ang = root.AssemblyAngularVelocity
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end
    local ok, result = pcall(fn)
    if root then
        if saved.vel then
            root.AssemblyLinearVelocity = saved.vel
        end
        if saved.ang then
            root.AssemblyAngularVelocity = saved.ang
        end
    end
    if ok then
        return result
    end
    return nil
end

function SpreadUtil.alignPayloadToAim(payload, cam, aimPoint)
    if type(payload) ~= "table" or not cam then
        return payload
    end
    local lv = SpreadUtil.aimUnitVector(cam, aimPoint)
    SpreadUtil.zeroTableDeep(payload, 0)
    payload.direction = lv
    payload.dir = lv
    if payload.look ~= nil and typeof(payload.look) == "Vector3" then
        payload.look = lv
    end
    if typeof(payload.origin) ~= "Vector3" then
        payload.origin = cam.CFrame.Position
    end
    if payload.x ~= nil then
        payload.x, payload.y, payload.z = lv.X, lv.Y, lv.Z
    end
    return payload
end

function SpreadUtil.patchFirePayload(payload)
    if type(payload) ~= "table" then
        return payload
    end
    local cam = workspace.CurrentCamera
    return SpreadUtil.alignPayloadToAim(SpreadUtil.zeroTableDeep(SpreadUtil.cloneTable(payload), 0), cam, nil)
end

function SpreadUtil.patchFireArgs(args)
    local cam = workspace.CurrentCamera
    for i = 1, #args do
        if type(args[i]) == "table" then
            args[i] = SpreadUtil.alignPayloadToAim(SpreadUtil.zeroTableDeep(args[i], 0), cam, nil)
        end
    end
    return args
end

function SpreadUtil._hookPresentationUpdate(mod)
    local orig = mod.update
    if type(orig) ~= "function" then
        return
    end
    mod.update = function(...)
        if SpreadUtil.configOn() then
            local packed = table.pack(...)
            for i = 1, packed.n do
                if type(packed[i]) == "table" then
                    SpreadUtil.zeroWeaponState(packed[i])
                    SpreadUtil.zeroTableDeep(packed[i], 0)
                end
            end
            local result = orig(table.unpack(packed, 1, packed.n))
            return result
        end
        return orig(...)
    end
    SpreadUtil._restoreGameHooks[#SpreadUtil._restoreGameHooks + 1] = function()
        mod.update = orig
    end
end

function SpreadUtil._hookClientWeaponNew(mod)
    local origNew = mod.new
    if type(origNew) ~= "function" then
        return
    end
    mod.new = function(...)
        local ws = origNew(...)
        SpreadUtil.trackState(ws)
        if SpreadUtil.configOn() then
            SpreadUtil.zeroWeaponState(ws)
        end
        return ws
    end
    SpreadUtil._restoreGameHooks[#SpreadUtil._restoreGameHooks + 1] = function()
        mod.new = origNew
    end
end

function SpreadUtil._hookApplyServerState(mod)
    local orig = mod.applyServerState
    if type(orig) ~= "function" or SpreadUtil._applyHooked then
        return
    end
    SpreadUtil._applyHooked = true
    mod.applyServerState = function(weaponState, ...)
        local result = orig(weaponState, ...)
        if SpreadUtil.configOn() then
            SpreadUtil.zeroWeaponState(weaponState)
        end
        return result
    end
    SpreadUtil._restoreGameHooks[#SpreadUtil._restoreGameHooks + 1] = function()
        mod.applyServerState = orig
        SpreadUtil._applyHooked = nil
    end
end

function SpreadUtil.installGameHooks()
    if SpreadUtil._gameHooksInstalled then
        return
    end
    local RS = game:GetService("ReplicatedStorage")
    local shared = RS:FindFirstChild("Shared")
    if not shared then
        return
    end
    local logic = shared:FindFirstChild("Logic")
    if logic then
        local cwsScript = logic:FindFirstChild("ClientWeaponState")
        if cwsScript then
            local ok, cws = pcall(require, cwsScript)
            if ok and type(cws) == "table" then
                SpreadUtil._hookClientWeaponNew(cws)
                SpreadUtil._hookApplyServerState(cws)
            end
        end
        local wpScript = logic:FindFirstChild("WeaponPresentation")
        if wpScript then
            local ok, wp = pcall(require, wpScript)
            if ok and type(wp) == "table" then
                SpreadUtil._hookPresentationUpdate(wp)
            end
        end
    end
    SpreadUtil._gameHooksInstalled = true
end

function SpreadUtil.startMaintenance(runService)
    if SpreadUtil._maintConn then
        return
    end
    SpreadUtil.installGameHooks()
    SpreadUtil._maintConn = runService.Heartbeat:Connect(function()
        if not SpreadUtil.configOn() then
            return
        end
        if not SpreadUtil._statesDiscovered then
            SpreadUtil.discoverWeaponStates()
            SpreadUtil._statesDiscovered = true
        end
        local audit = getgenv().BetaAudit
        local ws = audit and audit.placeProfile and audit.placeProfile._lastWeaponState
        if ws then
            SpreadUtil.zeroWeaponState(ws)
        end
        for state in pairs(SpreadUtil._trackedStates) do
            if type(state) == "table" then
                SpreadUtil.zeroWeaponState(state)
            else
                SpreadUtil._trackedStates[state] = nil
            end
        end
    end)
end

function SpreadUtil.stopMaintenance()
    if SpreadUtil._maintConn then
        SpreadUtil._maintConn:Disconnect()
        SpreadUtil._maintConn = nil
    end
end

function SpreadUtil.uninstallGameHooks()
    SpreadUtil.stopMaintenance()
    for i = #SpreadUtil._restoreGameHooks, 1, -1 do
        pcall(SpreadUtil._restoreGameHooks[i])
    end
    SpreadUtil._restoreGameHooks = {}
    SpreadUtil._gameHooksInstalled = false
end

return SpreadUtil