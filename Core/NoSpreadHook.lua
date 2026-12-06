--[[ No spread without hookfunction on Spread/ShotDirection (those run every frame and lag). ]]

local NoSpreadHook = {
    _installed = false,
    _predictConn = nil,
    _shotDirRestore = nil,
    _spreadRestore = nil,
}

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

local function noSpreadOn()
    local audit = getgenv().BetaAudit
    local cfg = audit and audit.config and audit.config.aim
    return cfg and cfg.noSpread == true
end

local function shotOrigin(payload, audit)
    local cam = workspace.CurrentCamera
    if typeof(payload.origin) == "Vector3" then
        return payload.origin
    end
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

function NoSpreadHook.straightenFirePayload(payload)
    if type(payload) ~= "table" or not noSpreadOn() then
        return payload
    end
    local audit = getgenv().BetaAudit
    local cam = workspace.CurrentCamera
    if not cam then
        return payload
    end
    local origin = shotOrigin(payload, audit)
    if typeof(origin) ~= "Vector3" then
        return payload
    end
    local look = cam.CFrame.LookVector
    if look.Magnitude < 1e-4 then
        return payload
    end
    local patcher = audit and audit.wallbangFire
    if patcher and patcher.apply then
        return patcher.apply(payload, {
            origin = origin,
            direction = look.Unit,
            hitPos = origin + look * 800,
            hit = { Position = origin + look * 800, Normal = -look },
        })
    end
    if typeof(payload.aimDir) == "Vector3" then
        payload.aimDir = look.Unit
    end
    return payload
end

local function hookShotDirection()
    if NoSpreadHook._shotDirRestore then
        return
    end
    local hu = getgenv().BetaAudit and getgenv().BetaAudit.hookUtil
    if not hu or not hu.hookClosure then
        return
    end
    local RS = game:GetService("ReplicatedStorage")
    local shared = RS:FindFirstChild("Shared")
    local mod = shared and shared.Logic and shared.Logic:FindFirstChild("ShotDirection")
    if not mod or not mod:IsA("ModuleScript") then
        return
    end
    local SD = require(mod)
    if type(SD.compute) ~= "function" then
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
        NoSpreadHook._shotDirRestore = restore
    end
end

local function hookSpreadBloom()
    if NoSpreadHook._spreadRestore then
        return
    end
    local hu = getgenv().BetaAudit and getgenv().BetaAudit.hookUtil
    if not hu or not hu.hookClosure then
        return
    end
    local RS = game:GetService("ReplicatedStorage")
    local shared = RS:FindFirstChild("Shared")
    local mod = shared and shared.Logic and shared.Logic:FindFirstChild("Spread")
    if not mod or not mod:IsA("ModuleScript") then
        return
    end
    local Spread = require(mod)
    if type(Spread.shotBloom) ~= "function" then
        return
    end
    local _, restore = hu.hookClosure(Spread.shotBloom, function(orig, ...)
        if noSpreadOn() then
            return 0, 0
        end
        return orig(...)
    end)
    if restore then
        NoSpreadHook._spreadRestore = restore
    end
end

function NoSpreadHook.install()
    if NoSpreadHook._installed then
        hookShotDirection()
        hookSpreadBloom()
        return true
    end
    local audit = getgenv().BetaAudit
    local pp = audit and audit.placeProfile
    if not pp or not pp.addPredictModifier then
        return false
    end
    NoSpreadHook._predictConn = pp.addPredictModifier(function(ws, _t, _f1, look)
        if not noSpreadOn() then
            return
        end
        NoSpreadHook.zeroWeaponBloom(ws)
        local audit = getgenv().BetaAudit
        local aimUtil = audit and audit.aimUtil
        local cam = workspace.CurrentCamera
        if aimUtil and cam and aimUtil.syncLookToCamera then
            return { look = aimUtil.syncLookToCamera(cam, look, audit) }
        end
    end)
    hookShotDirection()
    hookSpreadBloom()
    if pp.ensureWeaponHooks then
        pcall(pp.ensureWeaponHooks)
    end
    if pp.syncNetEventHook then
        pcall(pp.syncNetEventHook)
    end
    NoSpreadHook._installed = NoSpreadHook._predictConn ~= nil
    return NoSpreadHook._installed
end

function NoSpreadHook.uninstall()
    if NoSpreadHook._predictConn then
        pcall(function()
            NoSpreadHook._predictConn:Disconnect()
        end)
        NoSpreadHook._predictConn = nil
    end
    if NoSpreadHook._shotDirRestore then
        pcall(NoSpreadHook._shotDirRestore)
        NoSpreadHook._shotDirRestore = nil
    end
    if NoSpreadHook._spreadRestore then
        pcall(NoSpreadHook._spreadRestore)
        NoSpreadHook._spreadRestore = nil
    end
    NoSpreadHook._installed = false
end

return NoSpreadHook