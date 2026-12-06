local SpreadUtil = {}

local PENALTY_KEYS = {
    bloom = true,
    spread = true,
    inaccuracy = true,
    dispersion = true,
    recoil = true,
    kick = true,
    penalty = true,
    movement = true,
    move = true,
    velocity = true,
    vel = true,
    speed = true,
    airborne = true,
    jumping = true,
    falling = true,
    crouch = true,
    accuracy = true,
    stab = true,
    sway = true,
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

local function keyLower(k)
    return type(k) == "string" and string.lower(k) or ""
end

local function isPenaltyKey(k)
    local lk = keyLower(k)
    if PENALTY_KEYS[lk] then
        return true
    end
    for word in string.gmatch(lk, "[%a]+") do
        if PENALTY_KEYS[word] then
            return true
        end
    end
    return false
end

function SpreadUtil.configOn()
    local audit = getgenv().BetaAudit
    return audit and audit.config and audit.config.aim and audit.config.aim.noSpread == true
end

function SpreadUtil.aimVector(cam, audit)
    cam = cam or workspace.CurrentCamera
    if not cam then
        return Vector3.new(0, 0, -1)
    end
    local util = audit and audit.viewmodelUtil
    if util and util.muzzlePosition then
        local muzzle = util.muzzlePosition(cam)
        if typeof(muzzle) == "Vector3" then
            local lv = cam.CFrame.LookVector
            return lv.Magnitude > 0 and lv.Unit or Vector3.new(0, 0, -1)
        end
    end
    local lv = cam.CFrame.LookVector
    return lv.Magnitude > 0 and lv.Unit or Vector3.new(0, 0, -1)
end

function SpreadUtil.zeroPenaltyFields(tbl)
    if type(tbl) ~= "table" then
        return
    end
    for k, v in pairs(tbl) do
        if type(v) == "number" and isPenaltyKey(k) then
            tbl[k] = 0
        end
    end
end

function SpreadUtil.maintainWeaponState(weaponState)
    if type(weaponState) ~= "table" then
        return
    end
    SpreadUtil.zeroPenaltyFields(weaponState)
    if type(weaponState.bloom) == "number" then
        weaponState.bloom = 0
    else
        weaponState.bloom = 0
    end
    if weaponState.shotInBurst ~= nil then
        weaponState.shotInBurst = 0
    end
end

function SpreadUtil.scanWeaponStates()
    if not getgc then
        return
    end
    for _, v in ipairs(getgc(true)) do
        if type(v) == "table" and rawget(v, "bloom") ~= nil and rawget(v, "localSeq") ~= nil then
            SpreadUtil.maintainWeaponState(v)
        end
    end
end

function SpreadUtil.flattenLook(look, cam, audit)
    if type(look) ~= "table" then
        look = {}
    end
    local lv = SpreadUtil.aimVector(cam, audit)
    for k in pairs(DIRECTION_KEYS) do
        if look[k] ~= nil then
            if k == "forward" or k == "direction" or k == "dir" or k == "aim" or k == "look" then
                if typeof(look[k]) == "Vector3" then
                    look[k] = lv
                end
            end
        end
    end
    look.x, look.y, look.z = lv.X, lv.Y, lv.Z
    if look.lookX ~= nil or look.lookY ~= nil or look.lookZ ~= nil then
        look.lookX, look.lookY, look.lookZ = lv.X, lv.Y, lv.Z
    end
    if look.forward ~= nil then
        look.forward = lv
    end
    if look.direction ~= nil then
        look.direction = lv
    end
    if look.dir ~= nil then
        look.dir = lv
    end
    if look.yaw ~= nil then
        look.yaw = math.atan2(-lv.X, -lv.Z)
    end
    if look.pitch ~= nil then
        look.pitch = math.asin(math.clamp(lv.Y, -1, 1))
    end
    SpreadUtil.zeroPenaltyFields(look)
    for k, v in pairs(look) do
        if type(v) == "number" and (keyLower(k):find("move") or keyLower(k):find("vel") or keyLower(k):find("air")) then
            look[k] = 0
        end
    end
    return look
end

function SpreadUtil.applyPreShot(weaponState, look)
    if not SpreadUtil.configOn() then
        return look
    end
    local audit = getgenv().BetaAudit
    SpreadUtil.maintainWeaponState(weaponState)
    local cam = workspace.CurrentCamera
    local out = look
    if type(look) == "table" then
        if table.clone then
            out = table.clone(look)
        else
            out = {}
            for k, v in pairs(look) do
                out[k] = v
            end
        end
    else
        out = {}
    end
    return SpreadUtil.flattenLook(out, cam, audit)
end

return SpreadUtil