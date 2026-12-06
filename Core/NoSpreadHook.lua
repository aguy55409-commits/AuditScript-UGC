--[[ No spread: bloom zero on predict + optional Fire aimDir align (no ShotDirection hooks). ]]

local NoSpreadHook = {
    _installed = false,
    _predictConn = nil,
}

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
    local cfg = audit and audit.config and audit.config.aim
    if cfg and (cfg.silentAim == true or cfg.ragebot == true) then
        return payload
    end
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

function NoSpreadHook.install()
    if NoSpreadHook._installed then
        return true
    end
    local audit = getgenv().BetaAudit
    local pp = audit and audit.placeProfile
    if not pp or not pp.addPredictModifier then
        return false
    end
    NoSpreadHook._predictConn = pp.addPredictModifier(function(ws)
        if noSpreadOn() then
            NoSpreadHook.zeroWeaponBloom(ws)
        end
    end)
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
    NoSpreadHook._installed = false
end

return NoSpreadHook