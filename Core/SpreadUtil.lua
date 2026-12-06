local SpreadUtil = {}

local LOOK_PENALTY = {
    bloom = true,
    spread = true,
    inaccuracy = true,
    dispersion = true,
    recoil = true,
    penalty = true,
    movement = true,
    move = true,
    velocity = true,
    vel = true,
    speed = true,
    airborne = true,
    jumping = true,
    falling = true,
    moving = true,
    ismoving = true,
    accuracy = true,
    stab = true,
    sway = true,
}

local DIRECTION_PAYLOAD_KEYS = {
    "direction",
    "dir",
    "forward",
    "look",
    "aim",
    "velocity",
}

function SpreadUtil.configOn()
    local audit = getgenv().BetaAudit
    return audit and audit.config and audit.config.aim and audit.config.aim.noSpread == true
end

function SpreadUtil.cameraLook(cam)
    cam = cam or workspace.CurrentCamera
    if not cam then
        return Vector3.new(0, 0, -1)
    end
    local lv = cam.CFrame.LookVector
    return lv.Magnitude > 0.001 and lv.Unit or Vector3.new(0, 0, -1)
end

function SpreadUtil.zeroWeaponState(weaponState)
    if type(weaponState) ~= "table" then
        return
    end
    if weaponState.bloom ~= nil then
        weaponState.bloom = 0
    end
    if weaponState.shotInBurst ~= nil then
        weaponState.shotInBurst = 0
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
    for k, v in pairs(weaponState) do
        if type(k) == "string" and LOOK_PENALTY[string.lower(k)] and type(v) == "number" then
            weaponState[k] = 0
        end
    end
end

function SpreadUtil.flattenLook(look, cam)
    if type(look) ~= "table" then
        look = {}
    elseif table.clone then
        look = table.clone(look)
    else
        local copy = {}
        for k, v in pairs(look) do
            copy[k] = v
        end
        look = copy
    end
    local lv = SpreadUtil.cameraLook(cam)
    look.x, look.y, look.z = lv.X, lv.Y, lv.Z
    if look.lookX ~= nil or look.lookY ~= nil or look.lookZ ~= nil then
        look.lookX, look.lookY, look.lookZ = lv.X, lv.Y, lv.Z
    end
    if typeof(look.forward) == "Vector3" then
        look.forward = lv
    end
    if typeof(look.direction) == "Vector3" then
        look.direction = lv
    end
    if typeof(look.dir) == "Vector3" then
        look.dir = lv
    end
    if look.yaw ~= nil then
        look.yaw = math.atan2(-lv.X, -lv.Z)
    end
    if look.pitch ~= nil then
        look.pitch = math.asin(math.clamp(lv.Y, -1, 1))
    end
    for k, v in pairs(look) do
        if type(k) == "string" then
            local lk = string.lower(k)
            if LOOK_PENALTY[lk] then
                if type(v) == "number" then
                    look[k] = 0
                elseif typeof(v) == "Vector3" and (lk == "velocity" or lk == "vel" or lk == "movement") then
                    look[k] = Vector3.zero
                elseif type(v) == "boolean" and (lk == "moving" or lk == "ismoving" or lk == "airborne") then
                    look[k] = false
                end
            end
        end
    end
    return look
end

function SpreadUtil.shieldedCall(fn, ...)
    if not SpreadUtil.configOn() or type(fn) ~= "function" then
        return fn(...)
    end
    local argc = select("#", ...)
    local args = table.pack(...)
    local saved = {
        random = math.random,
        randomseed = math.randomseed,
    }
    math.random = function(a, b)
        if a == nil and b == nil then
            return 0.5
        end
        if b == nil then
            return 0
        end
        return a
    end
    math.randomseed = function() end
    local ok, r1, r2, r3, r4 = pcall(function()
        return fn(table.unpack(args, 1, argc))
    end)
    math.random = saved.random
    math.randomseed = saved.randomseed
    if not ok then
        error(r1)
    end
    return r1, r2, r3, r4
end

function SpreadUtil.patchFirePayload(payload)
    if not SpreadUtil.configOn() or type(payload) ~= "table" then
        return
    end
    local lv = SpreadUtil.cameraLook()
    for _, key in ipairs(DIRECTION_PAYLOAD_KEYS) do
        if typeof(payload[key]) == "Vector3" then
            payload[key] = lv
        end
    end
    if type(payload.x) == "number" and type(payload.y) == "number" and type(payload.z) == "number" then
        payload.x, payload.y, payload.z = lv.X, lv.Y, lv.Z
    end
    if type(payload.lookX) == "number" then
        payload.lookX, payload.lookY, payload.lookZ = lv.X, lv.Y, lv.Z
    end
    for k, v in pairs(payload) do
        if type(k) == "string" and LOOK_PENALTY[string.lower(k)] and type(v) == "number" then
            payload[k] = 0
        end
    end
end

function SpreadUtil.applyPreShot(weaponState, look)
    if not SpreadUtil.configOn() then
        return look
    end
    SpreadUtil.zeroWeaponState(weaponState)
    local cam = workspace.CurrentCamera
    return SpreadUtil.flattenLook(look, cam)
end

function SpreadUtil.applyPostShot(weaponState, shotResult)
    if not SpreadUtil.configOn() then
        return shotResult
    end
    SpreadUtil.zeroWeaponState(weaponState)
    local lv = SpreadUtil.cameraLook()
    if type(shotResult) == "table" then
        for k, v in pairs(shotResult) do
            if type(k) == "string" and LOOK_PENALTY[string.lower(k)] and type(v) == "number" then
                shotResult[k] = 0
            end
        end
        if typeof(shotResult.direction) == "Vector3" then
            shotResult.direction = lv
        end
        if typeof(shotResult.dir) == "Vector3" then
            shotResult.dir = lv
        end
        if type(shotResult.after) == "table" then
            SpreadUtil.zeroWeaponState(shotResult.after)
        end
    end
    SpreadUtil.zeroWeaponState(weaponState)
    return shotResult
end

function SpreadUtil.maintainBloom(profile)
    if not SpreadUtil.configOn() or not profile then
        return
    end
    local ws = profile._lastWeaponState
    if ws then
        SpreadUtil.zeroWeaponState(ws)
    end
end

function SpreadUtil.ensureWeaponStatsHooks(app)
    if not SpreadUtil.configOn() then
        SpreadUtil.releaseWeaponStatsHooks()
        return
    end
    if SpreadUtil._wsHookReady then
        return
    end
    local WeaponStatsHook = SpreadUtil._weaponStatsHookModule
    if not WeaponStatsHook then
        return
    end
    WeaponStatsHook.install({
        placeProfile = app and app.placeProfile,
        hookUtil = app and app.hookUtil,
        spreadUtil = SpreadUtil,
    })
    SpreadUtil._wsHookReady = true
end

function SpreadUtil.releaseWeaponStatsHooks()
    local WeaponStatsHook = SpreadUtil._weaponStatsHookModule
    if WeaponStatsHook then
        WeaponStatsHook.release()
    end
    SpreadUtil._wsHookReady = false
end

function SpreadUtil.setWeaponStatsHookModule(mod)
    SpreadUtil._weaponStatsHookModule = mod
end

return SpreadUtil