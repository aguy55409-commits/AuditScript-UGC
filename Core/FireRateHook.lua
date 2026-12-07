--[[ Client fire-rate / cooldown hooks for audit rapid-fire probes. ]]

local FireRateHook = {
    _installed = false,
    _restores = {},
}

local SKIP = {
    predictshot = true,
    fireat = true,
    getweaponstate = true,
}

local TIME_KEY = {
    cooldown = true,
    nextshot = true,
    nextfire = true,
    fireready = true,
    shotready = true,
    refire = true,
    delay = true,
    interval = true,
    rate = true,
    rpm = true,
}

local function rapidOn()
    local audit = getgenv().BetaAudit
    return audit and audit.config and audit.config.aim and audit.config.aim.rapidFire == true
end

local function gunEquipped(weaponState, deps)
    if type(weaponState) ~= "table" then
        return false
    end
    local we = deps and deps.weaponEquip
    if we and we.isGunEquippedState then
        return we.isGunEquippedState(weaponState)
    end
    local audit = getgenv().BetaAudit
    we = audit and audit.weaponEquip
    if we and we.isGunEquippedState then
        return we.isGunEquippedState(weaponState)
    end
    return false
end

local function keyLooksTimer(name)
    if type(name) ~= "string" then
        return false
    end
    local lk = string.lower(name)
    if string.find(lk, "lastfire", 1, true) or string.find(lk, "lastshot", 1, true) then
        return true
    end
    for token in pairs(TIME_KEY) do
        if string.find(lk, token, 1, true) then
            return true
        end
    end
    return false
end

local function zeroFireTimers(weaponState)
    if type(weaponState) ~= "table" then
        return
    end
    local now = workspace:GetServerTimeNow()
    for k, v in pairs(weaponState) do
        if type(k) == "string" then
            if keyLooksTimer(k) then
                pcall(function()
                    if type(v) == "number" then
                        if string.find(string.lower(k), "last", 1, true) then
                            weaponState[k] = now - 1e6
                        else
                            weaponState[k] = 0
                        end
                    elseif type(v) == "table" then
                        for tk, tv in pairs(v) do
                            if type(tv) == "number" and type(tk) == "string" and keyLooksTimer(tk) then
                                v[tk] = 0
                            end
                        end
                    end
                end)
            end
        end
    end
    if weaponState.shotInBurst ~= nil then
        pcall(function()
            weaponState.shotInBurst = 0
        end)
    end
    pcall(function()
        weaponState.nextFireAt = 0
        weaponState.canFireAt = 0
    end)
end

function FireRateHook.zeroWeaponFireTimers(weaponState)
    zeroFireTimers(weaponState)
end

local function fnLooksFireRate(name)
    if type(name) ~= "string" then
        return false
    end
    local lk = string.lower(name)
    if SKIP[lk] then
        return false
    end
    if lk == "canfire" then
        return true
    end
    if string.find(lk, "fire", 1, true) and (string.find(lk, "cool", 1, true) or string.find(lk, "delay", 1, true) or string.find(lk, "interval", 1, true) or string.find(lk, "rate", 1, true)) then
        return true
    end
    if string.find(lk, "cooldown", 1, true) or string.find(lk, "refire", 1, true) then
        return true
    end
    if lk == "wantsshot" or lk == "triggershot" then
        return true
    end
    return false
end

local function wrapFn(owner, name, orig, hookUtil, deps)
    local lk = string.lower(name)
    local function handler(oldFn, ...)
        if not rapidOn() then
            return oldFn(...)
        end
        local args = table.pack(...)
        for i = 1, args.n do
            if type(args[i]) == "table" and rawget(args[i], "bloom") ~= nil and rawget(args[i], "localSeq") ~= nil then
                if gunEquipped(args[i], deps) then
                    zeroFireTimers(args[i])
                end
            end
        end
        if lk == "canfire" then
            local ws = args[1]
            if gunEquipped(ws, deps) then
                zeroFireTimers(ws)
                local okCall, result = pcall(oldFn, ...)
                if okCall and result == true then
                    return true
                end
                return true
            end
            return oldFn(...)
        end
        if lk == "wantsshot" then
            return oldFn(...)
        end
        local results = table.pack(pcall(oldFn, ...))
        if not results[1] then
            return oldFn(...)
        end
        for i = 2, results.n do
            if type(results[i]) == "number" then
                results[i] = 0
            elseif type(results[i]) == "boolean" and lk == "canfire" then
                results[i] = true
            end
        end
        return table.unpack(results, 2, results.n)
    end
    local _, restore
    if hookUtil and hookUtil.hookClosure then
        _, restore = hookUtil.hookClosure(orig, handler)
    end
    if not restore and hookUtil and hookUtil.replace then
        local ok
        ok, _, restore = pcall(hookUtil.replace, owner, name, handler)
        if not ok then
            restore = nil
        end
    end
    return restore
end

local function hookTable(mod, tag, hookUtil, deps)
    if type(mod) ~= "table" then
        return 0
    end
    local n = 0
    for key, value in pairs(mod) do
        if type(key) == "string" and type(value) == "function" and fnLooksFireRate(key) then
            local restore = wrapFn(mod, key, value, hookUtil, deps)
            if restore then
                table.insert(FireRateHook._restores, restore)
                n += 1
            end
        end
    end
    return n
end

function FireRateHook.install(deps)
    deps = deps or {}
    if FireRateHook._installed then
        return true
    end
    local placeProfile = deps.placeProfile
    local hookUtil = deps.hookUtil
    FireRateHook._deps = deps
    if not placeProfile or not placeProfile.gameModules then
        return false
    end
    local ok, mods = pcall(placeProfile.gameModules)
    if not ok or not mods then
        return false
    end
    local total = 0
    if type(mods.ClientWeaponState) == "table" then
        total += hookTable(mods.ClientWeaponState, "CWS", hookUtil, deps)
        for key, value in pairs(mods.ClientWeaponState) do
            if type(key) == "string" and type(value) == "function" then
                local lk = string.lower(key)
                if lk == "applyserverstate" or lk == "syncfromserver" then
                    local function handler(oldFn, ...)
                        local results = table.pack(pcall(oldFn, ...))
                        if rapidOn() and results[1] then
                            for i = 2, results.n do
                                if type(results[i]) == "table" then
                                    zeroFireTimers(results[i])
                                end
                            end
                        end
                        if not results[1] then
                            return oldFn(...)
                        end
                        return table.unpack(results, 2, results.n)
                    end
                    local _, restore
                    if hookUtil and hookUtil.hookClosure then
                        _, restore = hookUtil.hookClosure(value, handler)
                    end
                    if not restore and hookUtil and hookUtil.replace then
                        local ok
                        ok, _, restore = pcall(hookUtil.replace, mods.ClientWeaponState, key, handler)
                        if not ok then
                            restore = nil
                        end
                    end
                    if restore then
                        table.insert(FireRateHook._restores, restore)
                        total += 1
                    end
                end
            end
        end
    end
    local shared = mods.Shared
    local logic = shared and shared:FindFirstChild("Logic")
    local wsScript = logic and logic:FindFirstChild("WeaponStats")
    if wsScript then
        local req = (getgenv and getgenv().AUDIT_REQUIRE) or require
        local weaponStats
        pcall(function()
            weaponStats = req(wsScript)
        end)
        if type(weaponStats) == "table" then
            total += hookTable(weaponStats, "WeaponStats", hookUtil, deps)
        end
    end
    FireRateHook._installed = total > 0
    if total > 0 then
        print("[Audit] Rapid fire hooks:", total)
    else
        warn("[Audit] Rapid fire: no hooks (need hookfunction); using predictShot modifier only")
    end
    return true
end

function FireRateHook.release()
    for i = #FireRateHook._restores, 1, -1 do
        pcall(FireRateHook._restores[i])
    end
    FireRateHook._restores = {}
    FireRateHook._installed = false
end

return FireRateHook