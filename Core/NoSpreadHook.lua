--[[ Zero weapon spread via Shared.Logic.Spread table hooks (no math.random). ]]

local NoSpreadHook = {
    _installed = false,
    _restores = {},
}

local function spreadModule()
    local RS = game:GetService("ReplicatedStorage")
    local shared = RS:FindFirstChild("Shared")
    local logic = shared and shared:FindFirstChild("Logic")
    local mod = logic and logic:FindFirstChild("Spread")
    if not mod then
        return nil
    end
    local req = (getgenv and getgenv().AUDIT_REQUIRE) or require
    return req(mod)
end

local function noSpreadOn()
    local audit = getgenv().BetaAudit
    local cfg = audit and audit.config and audit.config.aim
    return cfg and cfg.noSpread == true
end

local function hookReplace(owner, key, handler)
    local hookUtil = getgenv().BetaAudit and getgenv().BetaAudit.hookUtil
    if hookUtil and hookUtil.replace then
        return hookUtil.replace(owner, key, handler)
    end
    local orig = owner[key]
    if type(orig) ~= "function" then
        return nil, nil
    end
    owner[key] = function(...)
        return handler(orig, ...)
    end
    return orig, function()
        owner[key] = orig
    end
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

function NoSpreadHook.install()
    if NoSpreadHook._installed then
        return true
    end
    local Spread = spreadModule()
    if not Spread then
        return false
    end

    local pairsToHook = {
        shotBloom = function(orig, stats, bloom, shotInBurst)
            if noSpreadOn() then
                return 0, 0
            end
            return orig(stats, bloom, shotInBurst)
        end,
        bloomAt = function(orig, stats, bloom, dt)
            if noSpreadOn() then
                return 0
            end
            return orig(stats, bloom, dt)
        end,
        totalError = function(orig, stats, band, aiming, bloom)
            if noSpreadOn() then
                return 0, 0
            end
            return orig(stats, band, aiming, bloom)
        end,
    }

    for key, handler in pairs(pairsToHook) do
        if type(Spread[key]) == "function" then
            local _, restore = hookReplace(Spread, key, handler)
            if restore then
                table.insert(NoSpreadHook._restores, restore)
            end
        end
    end

    NoSpreadHook._installed = #NoSpreadHook._restores > 0
    return NoSpreadHook._installed
end

function NoSpreadHook.uninstall()
    for _, restore in ipairs(NoSpreadHook._restores) do
        pcall(restore)
    end
    table.clear(NoSpreadHook._restores)
    NoSpreadHook._installed = false
end

return NoSpreadHook