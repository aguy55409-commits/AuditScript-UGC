--[[ Hooks Shared.Logic.WeaponStats (+ bloom/spread helpers on ClientWeaponState). ]]

local WeaponStatsHook = {
    _installed = false,
    _restores = {},
    _hookedNames = {},
}

local SPREAD_FN = {
    bloom = true,
    spread = true,
    inacc = true,
    inaccur = true,
    dispersion = true,
    deviat = true,
    penalty = true,
    drift = true,
    sway = true,
    stab = true,
    recoil = true,
    kick = true,
    accur = true,
    angle = true,
    cone = true,
    offset = true,
    move = true,
    sample = true,
    ray = true,
}

local SKIP_FN = {
    summary = true,
    config = true,
    equipped = true,
    get = true,
    names = true,
    id = true,
}

local SKIP_CWS = {
    predictshot = true,
    wantsshot = true,
    canfire = true,
    fireat = true,
}

local function configOn()
    local audit = getgenv().BetaAudit
    return audit and audit.config and audit.config.aim and audit.config.aim.noSpread == true
end

local function fnLooksSpread(name)
    if type(name) ~= "string" then
        return false
    end
    local lk = string.lower(name)
    if SKIP_FN[lk] then
        return false
    end
    for token in pairs(SPREAD_FN) do
        if string.find(lk, token, 1, true) then
            return true
        end
    end
    if lk == "bloom" or lk == "spread" then
        return true
    end
    return false
end

local function scrubSpreadTable(t, depth)
    if type(t) ~= "table" or depth > 4 then
        return
    end
    for k, v in pairs(t) do
        if type(k) == "string" and fnLooksSpread(k) then
            if type(v) == "number" then
                t[k] = 0
            elseif type(v) == "table" then
                scrubSpreadTable(v, depth + 1)
            end
        end
    end
    if rawget(t, "bloom") ~= nil and type(t.bloom) == "number" then
        t.bloom = 0
    end
end

local function zeroWeaponArg(args, n)
    for i = 1, n do
        local a = args[i]
        if type(a) == "table" and rawget(a, "bloom") ~= nil then
            a.bloom = 0
            if a.shotInBurst ~= nil then
                a.shotInBurst = 0
            end
            if type(a.stability) == "number" then
                a.stability = 0
            elseif type(a.stability) == "table" then
                scrubSpreadTable(a.stability, 0)
            end
        end
    end
end

local function cameraLook()
    local spread = getgenv().BetaAudit and getgenv().BetaAudit.spreadUtil
    if spread and spread.cameraLook then
        return spread.cameraLook()
    end
    local cam = workspace.CurrentCamera
    if cam then
        return cam.CFrame.LookVector.Unit
    end
    return Vector3.new(0, 0, -1)
end

local function fnReturnsDirection(name)
    local lk = string.lower(name)
    return string.find(lk, "sample", 1, true)
        or string.find(lk, "ray", 1, true)
        or string.find(lk, "direction", 1, true)
        or string.find(lk, "forward", 1, true)
        or string.find(lk, "aim", 1, true)
end

local function wrapSpreadFunction(owner, name, orig, hookUtil)
    if type(orig) ~= "function" then
        return nil
    end
    local function handler(oldFn, ...)
        if not configOn() then
            return oldFn(...)
        end
        local args = table.pack(...)
        zeroWeaponArg(args, args.n)
        local results = table.pack(pcall(oldFn, table.unpack(args, 1, args.n)))
        if not results[1] then
            local now = os.clock()
            if now - (WeaponStatsHook._lastHookWarn or 0) > 3 then
                WeaponStatsHook._lastHookWarn = now
                warn("[Audit] WeaponStats hook error", name, results[2])
            end
            return oldFn(...)
        end
        local aimDir = cameraLook()
        local dirFn = fnReturnsDirection(name)
        for i = 2, results.n do
            local v = results[i]
            if dirFn and typeof(v) == "Vector3" then
                results[i] = aimDir
            elseif type(v) == "number" then
                results[i] = 0
            elseif type(v) == "table" then
                scrubSpreadTable(v, 0)
            end
        end
        return table.unpack(results, 2, results.n)
    end
    local _, restore
    if hookUtil and hookUtil.replace then
        _, restore = hookUtil.replace(owner, name, orig, handler)
    else
        owner[name] = function(...)
            return handler(orig, ...)
        end
        restore = function()
            owner[name] = orig
        end
    end
    return restore
end

local function wrapServerStateSync(owner, name, orig, hookUtil, spreadUtil)
    if type(orig) ~= "function" then
        return nil
    end
    local function handler(oldFn, ...)
        local results = table.pack(pcall(oldFn, ...))
        if not results[1] then
            return oldFn(...)
        end
        if configOn() and spreadUtil then
            for i = 2, results.n do
                if type(results[i]) == "table" then
                    spreadUtil.zeroWeaponState(results[i])
                end
            end
            local first = results[2]
            if type(first) == "table" then
                spreadUtil.zeroWeaponState(first)
            end
        end
        return table.unpack(results, 2, results.n)
    end
    local _, restore
    if hookUtil and hookUtil.replace then
        _, restore = hookUtil.replace(owner, name, orig, handler)
    else
        owner[name] = function(...)
            return handler(orig, ...)
        end
        restore = function()
            owner[name] = orig
        end
    end
    return restore
end

local function hookModuleTable(mod, tag, hookUtil, spreadUtil, skipCws)
    if type(mod) ~= "table" then
        return 0
    end
    local count = 0
    for key, value in pairs(mod) do
        if type(key) == "string" and type(value) == "function" then
            local lk = string.lower(key)
            if not (skipCws and SKIP_CWS[lk]) and fnLooksSpread(key) then
                local restore = wrapSpreadFunction(mod, key, value, hookUtil)
                if restore then
                    table.insert(WeaponStatsHook._restores, restore)
                    table.insert(WeaponStatsHook._hookedNames, tag .. "." .. key)
                    count += 1
                end
            elseif not (skipCws and SKIP_CWS[lk])
                and (key == "applyServerState" or key == "syncFromServer" or key == "applyState") then
                local restore = wrapServerStateSync(mod, key, value, hookUtil, spreadUtil)
                if restore then
                    table.insert(WeaponStatsHook._restores, restore)
                    table.insert(WeaponStatsHook._hookedNames, tag .. "." .. key)
                    count += 1
                end
            end
        end
    end
    return count
end

function WeaponStatsHook.install(deps)
    if WeaponStatsHook._installed then
        return WeaponStatsHook._hookedNames
    end
    deps = deps or {}
    local placeProfile = deps.placeProfile
    local hookUtil = deps.hookUtil
    local spreadUtil = deps.spreadUtil
    if not placeProfile or not placeProfile.gameModules then
        return {}
    end
    local ok, mods = pcall(placeProfile.gameModules)
    if not ok or not mods then
        warn("[Audit] WeaponStats hook: game modules unavailable")
        return {}
    end
    local shared = mods.Shared
    if not shared then
        return {}
    end
    local logic = shared:FindFirstChild("Logic")
    local wsScript = logic and logic:FindFirstChild("WeaponStats")
    local req = (getgenv and getgenv().AUDIT_REQUIRE) or require
    local weaponStats
    if wsScript and req then
        pcall(function()
            weaponStats = req(wsScript)
        end)
    end
    local total = 0
    if type(weaponStats) == "table" then
        total += hookModuleTable(weaponStats, "WeaponStats", hookUtil, spreadUtil, false)
    end
    if type(mods.ClientWeaponState) == "table" then
        total += hookModuleTable(mods.ClientWeaponState, "ClientWeaponState", hookUtil, spreadUtil, true)
    end
    WeaponStatsHook._installed = total > 0
    if total > 0 then
        print("[Audit] WeaponStats bloom hooks:", total, table.concat(WeaponStatsHook._hookedNames, ", "))
    else
        warn("[Audit] WeaponStats bloom hooks: none matched (predictShot path only)")
    end
    return WeaponStatsHook._hookedNames
end

function WeaponStatsHook.release()
    for i = #WeaponStatsHook._restores, 1, -1 do
        pcall(WeaponStatsHook._restores[i])
    end
    WeaponStatsHook._restores = {}
    WeaponStatsHook._hookedNames = {}
    WeaponStatsHook._installed = false
end

return WeaponStatsHook