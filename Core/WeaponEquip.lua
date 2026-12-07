--[[ Equipped primary/sidearm gun checks (UGC ClientWeaponState + WeaponConfig). ]]

local WeaponEquip = {
    _meta = nil,
}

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

local function meta()
    if WeaponEquip._meta then
        return WeaponEquip._meta
    end
    local m = {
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
            m.PRIMARY_SLOT = WC.PRIMARY_SLOT or m.PRIMARY_SLOT
            m.SIDEARM_SLOT = WC.SIDEARM_SLOT or m.SIDEARM_SLOT
            m.KNIFE_SLOT = WC.KNIFE_SLOT or m.KNIFE_SLOT
            m.BLADESTORM_SLOT = WC.BLADESTORM_SLOT or m.BLADESTORM_SLOT
            m.KNIFE_ID = WC.KNIFE or m.KNIFE_ID
            m.BLADESTORM_ID = WC.BLADESTORM or m.BLADESTORM_ID
            if type(WC.get) == "function" then
                m.getConfig = WC.get
            end
        end
    end
    local cwsMod = sharedChild("Logic", "ClientWeaponState")
    if cwsMod and cwsMod:IsA("ModuleScript") then
        local ok, CWS = pcall(auditRequire, cwsMod)
        if ok and type(CWS.equipped) == "function" then
            m.equipped = CWS.equipped
        end
    end
    WeaponEquip._meta = m
    return m
end

local function gunSlot(slot)
    local m = meta()
    return slot == m.PRIMARY_SLOT or slot == m.SIDEARM_SLOT
end

function WeaponEquip.isGunEquippedState(ws)
    if type(ws) ~= "table" then
        return false
    end
    if not gunSlot(ws.equippedSlot) then
        return false
    end
    local m = meta()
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
    return true
end

function WeaponEquip.weaponStateScore(ws)
    if WeaponEquip.isGunEquippedState(ws) then
        return 2
    end
    return 0
end

function WeaponEquip.equippedWeaponConfig(ws)
    if type(ws) ~= "table" then
        return nil
    end
    local m = meta()
    local eq = m.equipped and m.equipped(ws)
    if type(eq) ~= "table" or type(eq.id) ~= "string" then
        return nil
    end
    if not m.getConfig then
        return nil
    end
    local ok, cfg = pcall(m.getConfig, eq.id)
    if ok and type(cfg) == "table" then
        return cfg
    end
    return nil
end

function WeaponEquip.warm()
    meta()
end

return WeaponEquip