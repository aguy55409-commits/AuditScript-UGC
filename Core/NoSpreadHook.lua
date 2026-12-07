--[[ Perfect no spread: Shared.Logic.Spread bloom/error + ShotDirection.compute (UGC dumps). ]]

local NoSpreadHook = {
    _installed = false,
    _predictConn = nil,
    _restores = {},
}

local function noSpreadOn()
    local audit = getgenv().BetaAudit
    local cfg = audit and audit.config and audit.config.aim
    return cfg and cfg.noSpread == true
end

local function isLookDir(v)
    local t = typeof(v)
    return t == "Vector3" or t == "vector"
end

local function unitLook(v)
    if not isLookDir(v) then
        return nil
    end
    if typeof(v) == "Vector3" then
        return v.Magnitude > 1e-6 and v.Unit or v
    end
    local mag = vector.magnitude(v)
    if mag <= 1e-6 then
        return v
    end
    return vector.normalize(v)
end

local function shotOrigin(payload, audit)
    if type(payload) == "table" and typeof(payload.origin) == "Vector3" then
        return payload.origin
    end
    local cam = workspace.CurrentCamera
    if not cam then
        return nil
    end
    local util = audit and audit.viewmodelUtil
    if util and util.muzzlePosition then
        local muzzle = util.muzzlePosition(cam)
        if typeof(muzzle) == "Vector3" then
            return muzzle
        end
    end
    return cam.CFrame.Position
end

function NoSpreadHook.zeroWeaponBloom(weaponState)
    if type(weaponState) ~= "table" then
        return
    end
    pcall(function()
        weaponState.bloom = 0
        weaponState.shotInBurst = 0
    end)
end

function NoSpreadHook.maintainAllWeaponStates()
    if not noSpreadOn() or not getgc then
        return
    end
    for _, v in ipairs(getgc(true)) do
        if type(v) == "table" and rawget(v, "bloom") ~= nil and rawget(v, "localSeq") ~= nil then
            NoSpreadHook.zeroWeaponBloom(v)
        end
    end
end

function NoSpreadHook.straightenFirePayload(payload)
    if type(payload) ~= "table" or not noSpreadOn() then
        return payload
    end
    local cam = workspace.CurrentCamera
    if not cam then
        return payload
    end
    local audit = getgenv().BetaAudit
    local origin = shotOrigin(payload, audit)
    local look = cam.CFrame.LookVector
    if look.Magnitude < 1e-4 then
        return payload
    end
    local dir = look.Unit
    if typeof(origin) == "Vector3" and typeof(payload.aimDir) == "Vector3" then
        payload.aimDir = dir
    elseif typeof(payload.aimDir) == "Vector3" then
        payload.aimDir = dir
    end
    if typeof(payload.origin) ~= "Vector3" and typeof(origin) == "Vector3" then
        payload.origin = origin
    end
    return payload
end

local function logicModule(name)
    local RS = game:GetService("ReplicatedStorage")
    local shared = RS:FindFirstChild("Shared")
    local logic = shared and shared:FindFirstChild("Logic")
    local mod = logic and logic:FindFirstChild(name)
    if not mod or not mod:IsA("ModuleScript") then
        return nil
    end
    local req = (getgenv and getgenv().AUDIT_REQUIRE) or require
    local ok, lib = pcall(req, mod)
    if ok then
        return lib
    end
    return nil
end

local function hookSpreadApi()
    local hu = getgenv().BetaAudit and getgenv().BetaAudit.hookUtil
    if not hu or not hu.hookClosure then
        return
    end
    local Spread = logicModule("Spread")
    if not Spread then
        return
    end
    local specs = {
        shotBloom = function(orig, ...)
            if noSpreadOn() then
                return 0, 0
            end
            return orig(...)
        end,
        bloomAt = function(orig, ...)
            if noSpreadOn() then
                return 0
            end
            return orig(...)
        end,
        totalError = function(orig, ...)
            if noSpreadOn() then
                return 0, 0
            end
            return orig(...)
        end,
    }
    for key, handler in pairs(specs) do
        if type(Spread[key]) == "function" then
            local _, restore = hu.hookClosure(Spread[key], handler)
            if restore then
                table.insert(NoSpreadHook._restores, restore)
            end
        end
    end
end

local function hookShotDirection()
    local hu = getgenv().BetaAudit and getgenv().BetaAudit.hookUtil
    if not hu or not hu.hookClosure then
        return
    end
    local SD = logicModule("ShotDirection")
    if not SD or type(SD.compute) ~= "function" then
        return
    end
    local _, restore = hu.hookClosure(SD.compute, function(orig, baseDir, ...)
        if not noSpreadOn() then
            return orig(baseDir, ...)
        end
        local u = unitLook(baseDir)
        if u then
            return { u }
        end
        return orig(baseDir, ...)
    end)
    if restore then
        table.insert(NoSpreadHook._restores, restore)
    end
end

function NoSpreadHook.install()
    if NoSpreadHook._installed then
        NoSpreadHook.maintainAllWeaponStates()
        return true
    end
    local audit = getgenv().BetaAudit
    local pp = audit and audit.placeProfile
    if pp and pp.addPredictModifier then
        NoSpreadHook._predictConn = pp.addPredictModifier(function(ws)
            if not noSpreadOn() then
                return
            end
            NoSpreadHook.zeroWeaponBloom(ws)
        end)
    end
    hookSpreadApi()
    hookShotDirection()
    if pp and pp.ensureWeaponHooks then
        pcall(pp.ensureWeaponHooks)
    end
    if pp and pp.syncNetEventHook then
        pcall(pp.syncNetEventHook)
    end
    local cr = audit and audit.combatRemotes
    if cr and cr.sync then
        pcall(cr.sync)
    end
    NoSpreadHook._installed = true
    return true
end

function NoSpreadHook.uninstall()
    if NoSpreadHook._predictConn then
        pcall(function()
            NoSpreadHook._predictConn:Disconnect()
        end)
        NoSpreadHook._predictConn = nil
    end
    for i = #NoSpreadHook._restores, 1, -1 do
        pcall(NoSpreadHook._restores[i])
        NoSpreadHook._restores[i] = nil
    end
    NoSpreadHook._installed = false
    local cr = getgenv().BetaAudit and getgenv().BetaAudit.combatRemotes
    if cr and cr.sync then
        pcall(cr.sync)
    end
end

return NoSpreadHook