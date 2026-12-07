--[[ No spread: zero bloom only inside predictShot; straighten Fire payloads (no global ShotDirection). ]]

local NoSpreadHook = {
    _installed = false,
    _restores = {},
}

local function noSpreadOn()
    local audit = getgenv().BetaAudit
    local cfg = audit and audit.config and audit.config.aim
    return cfg and cfg.noSpread == true
end

local function inPredictShot()
    local pp = getgenv().BetaAudit and getgenv().BetaAudit.placeProfile
    return pp and pp._inPredictShot == true
end

function NoSpreadHook.straightenFirePayload(payload)
    if type(payload) ~= "table" or not noSpreadOn() then
        return payload
    end
    local cam = workspace.CurrentCamera
    if not cam then
        return payload
    end
    local look = cam.CFrame.LookVector
    if look.Magnitude < 1e-4 then
        return payload
    end
    local dir = look.Unit
    if typeof(payload.aimDir) == "Vector3" then
        payload.aimDir = dir
    end
    local d = payload.direction or payload.dir
    if typeof(d) == "Vector3" then
        if payload.direction then
            payload.direction = dir
        else
            payload.dir = dir
        end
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
    if not Spread or type(Spread.shotBloom) ~= "function" then
        return
    end
    local _, restore = hu.hookClosure(Spread.shotBloom, function(orig, ...)
        if noSpreadOn() and inPredictShot() then
            return 0, 0
        end
        return orig(...)
    end)
    if restore then
        table.insert(NoSpreadHook._restores, restore)
    end
end

function NoSpreadHook.install()
    if NoSpreadHook._installed then
        return true
    end
    hookSpreadApi()
    local audit = getgenv().BetaAudit
    local pp = audit and audit.placeProfile
    if pp and pp.ensureWeaponHooks then
        pcall(pp.ensureWeaponHooks)
    end
    local cr = audit and audit.combatRemotes
    if cr and cr.sync then
        pcall(cr.sync)
    end
    NoSpreadHook._installed = true
    return true
end

function NoSpreadHook.uninstall()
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