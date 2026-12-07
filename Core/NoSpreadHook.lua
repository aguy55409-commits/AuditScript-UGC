--[[ No spread: only primary/sidearm guns; bloom zero inside predictShot; straighten own Fire payloads. ]]

local NoSpreadHook = {
    _installed = false,
    _restores = {},
    _weaponMeta = nil,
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

local function auditRequire(mod)
    local req = (getgenv and getgenv().AUDIT_REQUIRE) or require
    return req(mod)
end

local function sharedChild(...)
    local RS = game:GetService("ReplicatedStorage")
    local node = RS:FindFirstChild("Shared")
    for _, name in ipairs({ ... }) do
        if not node then
            return nil
        end
        node = node:FindFirstChild(name)
    end
    return node
end

local function weaponMeta()
    if NoSpreadHook._weaponMeta then
        return NoSpreadHook._weaponMeta
    end
    local meta = {
        PRIMARY_SLOT = 1,
        SIDEARM_SLOT = 2,
        KNIFE_SLOT = 3,
        BLADESTORM_SLOT = 5,
        KNIFE_ID = "Knife",
        BLADESTORM_ID = "Bladestorm",
        getConfig = nil,
        equipped = nil,
    }
    local cfgMod = sharedChild("Config", "WeaponConfig")
    if cfgMod and cfgMod:IsA("ModuleScript") then
        local ok, WC = pcall(auditRequire, cfgMod)
        if ok and type(WC) == "table" then
            meta.PRIMARY_SLOT = WC.PRIMARY_SLOT or meta.PRIMARY_SLOT
            meta.SIDEARM_SLOT = WC.SIDEARM_SLOT or meta.SIDEARM_SLOT
            meta.KNIFE_SLOT = WC.KNIFE_SLOT or meta.KNIFE_SLOT
            meta.BLADESTORM_SLOT = WC.BLADESTORM_SLOT or meta.BLADESTORM_SLOT
            meta.KNIFE_ID = WC.KNIFE or meta.KNIFE_ID
            meta.BLADESTORM_ID = WC.BLADESTORM or meta.BLADESTORM_ID
            if type(WC.get) == "function" then
                meta.getConfig = WC.get
            end
        end
    end
    local cwsMod = sharedChild("Logic", "ClientWeaponState")
    if cwsMod and cwsMod:IsA("ModuleScript") then
        local ok, CWS = pcall(auditRequire, cwsMod)
        if ok and type(CWS.equipped) == "function" then
            meta.equipped = CWS.equipped
        end
    end
    NoSpreadHook._weaponMeta = meta
    return meta
end

local function gunSlot(equippedSlot)
    local m = weaponMeta()
    return equippedSlot == m.PRIMARY_SLOT or equippedSlot == m.SIDEARM_SLOT
end

function NoSpreadHook.isGunEquippedState(ws)
    if type(ws) ~= "table" then
        return false
    end
    local slot = ws.equippedSlot
    if not gunSlot(slot) then
        return false
    end
    local m = weaponMeta()
    local eq = m.equipped and m.equipped(ws)
    if type(eq) ~= "table" or type(eq.id) ~= "string" then
        return false
    end
    if eq.id == m.KNIFE_ID or eq.id == m.BLADESTORM_ID then
        return false
    end
    if m.getConfig then
        local ok, cfg = pcall(m.getConfig, eq.id)
        if not ok or type(cfg) ~= "table" then
            return false
        end
        if type(cfg.magazine) ~= "number" and type(cfg.fireRate) ~= "number" then
            return false
        end
    end
    return true, eq.id
end

function NoSpreadHook.weaponStateScore(ws)
    if not NoSpreadHook.isGunEquippedState(ws) then
        return 0
    end
    return 2
end

function NoSpreadHook.shouldApplyToPayload(payload)
    if type(payload) ~= "table" or not noSpreadOn() then
        return false
    end
    local pp = getgenv().BetaAudit and getgenv().BetaAudit.placeProfile
    local ws = pp and (pp._lastWeaponState or (pp.getWeaponState and pp.getWeaponState()))
    local okGun, equippedId = NoSpreadHook.isGunEquippedState(ws)
    if not okGun then
        return false
    end
    local wid = payload.weaponId or payload.weapon
    if wid == nil then
        return true
    end
    return tostring(wid) == tostring(equippedId)
end

function NoSpreadHook.straightenFirePayload(payload)
    if not NoSpreadHook.shouldApplyToPayload(payload) then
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
    local mod = sharedChild("Logic", name)
    if not mod or not mod:IsA("ModuleScript") then
        return nil
    end
    local ok, lib = pcall(auditRequire, mod)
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
            local pp = getgenv().BetaAudit and getgenv().BetaAudit.placeProfile
            local ws = pp and pp._lastWeaponState
            if NoSpreadHook.isGunEquippedState(ws) then
                return 0, 0
            end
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
    weaponMeta()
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