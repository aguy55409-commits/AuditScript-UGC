--[[ Beta Security Audit Toolkit — authorized testing only ]]

getgenv().AUDIT_VERSION = getgenv().AUDIT_VERSION or "audit-0.12.4"

local ROOT = (getgenv and getgenv().AUDIT_ROOT) or "AuditScript"

local function importLoader()
    local g = getgenv and getgenv()
    return (g and g.AUDIT_LOAD) or loadstring or load
end

local function import(path)
    local read = readfile or (syn and syn.readfile)
    if not read then
        error("[Audit] readfile required")
    end
    local full = ROOT .. "/" .. path
    local src = read(full)
    if not src or src == "" then
        error("[Audit] missing " .. full)
    end
    local loader = importLoader()
    if not loader then
        error("[Audit] loadstring/load required")
    end
    local chunk, err = loader(src, full)
    if not chunk then
        error("[Audit] compile " .. full .. ": " .. tostring(err))
    end
    return chunk()
end

if getgenv().BetaAudit and getgenv().BetaAudit.placeProfile then
    pcall(function()
        getgenv().BetaAudit.placeProfile.dispose()
    end)
    getgenv().BetaAudit = nil
end

local Config = import("Config/Default.lua")
local HookUtil = import("Core/HookUtil.lua")
local PlaceProfile = import("Config/PlaceProfile.lua")
local SilentShot = import("Core/SilentShot.lua")

PlaceProfile.setHookUtil(HookUtil)
local Services = import("Core/Services.lua")
local TeamUtil = import("Core/TeamUtil.lua")
local Visibility = import("Core/Visibility.lua")
local PlayerRig = import("Core/PlayerRig.lua")
local ReportLog = import("Core/ReportLog.lua")
local ViewmodelUtil = import("Core/ViewmodelUtil.lua")

PlaceProfile.setSilentShot(SilentShot)

local AuditEsp = import("Features/AuditEsp.lua")
local TracerAudit = import("Features/TracerAudit.lua")
local AimCombat = import("Features/AimCombat.lua")
local WeaponStyle = import("Features/WeaponStyle.lua")
local UI = import("UI/Linoria.lua")

local expected = Config.place and Config.place.expectedPlaceId or 0
if expected ~= 0 and game.PlaceId ~= expected then
    warn(
        string.format(
            "[Audit] PlaceId %s != expected %s (set Config/Default.lua or use 0 to allow)",
            tostring(game.PlaceId),
            tostring(expected)
        )
    )
end

local report = ReportLog.new()
local localPlayer = Services.Players.LocalPlayer

local state = {
    config = Config,
    services = Services,
    placeProfile = PlaceProfile,
    silentShot = SilentShot,
    localPlayer = localPlayer,
    team = TeamUtil.new(Services, PlaceProfile, Config),
    visibility = Visibility,
    playerRig = PlayerRig,
    report = report,
    auditEsp = nil,
    tracers = nil,
    aimCombat = nil,
    weaponStyle = nil,
    viewmodelUtil = ViewmodelUtil,
}

if Config.viewmodel and not Config.weapon then
    Config.weapon = {
        enabled = Config.viewmodel.enabled,
        transparency = Config.viewmodel.transparency or 0,
        material = "Neon",
    }
end

state.auditEsp = AuditEsp.new(state)
state.tracers = TracerAudit.new(state)
state.aimCombat = AimCombat.new(state)
state.weaponStyle = WeaponStyle.new(state)

local function applyFeatures()
    if Config.visual.espEnabled then
        state.auditEsp:start()
    else
        state.auditEsp:stop()
    end
    if Config.tracers.enabled then
        state.tracers:start()
    else
        state.tracers:stop()
    end
    if Config.weapon and Config.weapon.enabled then
        state.weaponStyle:start()
    else
        state.weaponStyle:stop()
    end
    local a = Config.aim
    if a and (a.aimbot or a.silent or a.trigger or a.spin) then
        state.aimCombat:start()
    else
        state.aimCombat:stop()
    end
end

local function shutdown()
    state.auditEsp:stop()
    state.tracers:stop()
    state.weaponStyle:stop()
    state.aimCombat:stop()
    if PlaceProfile.dispose then
        pcall(PlaceProfile.dispose)
    end
    getgenv().BetaAudit = nil
end

state.ui = UI.build({
    state = state,
    onUnload = shutdown,
    applyFeatures = applyFeatures,
})

getgenv().BetaAudit = state

local hookOk, hookErr = pcall(function()
    PlaceProfile.ensureWeaponHooks()
    PlaceProfile._installNetHooks()
end)
if not hookOk then
    warn("[Audit] hook install failed:", hookErr)
end

applyFeatures()

report:add("Session", "Audit toolkit loaded " .. tostring(getgenv().AUDIT_VERSION))
print(
    "[Audit] loaded",
    Config.place.gameName,
    "PlaceId",
    game.PlaceId,
    "hooks predict=",
    tostring(PlaceProfile._predictHooked),
    "net=",
    tostring(PlaceProfile._netHooked)
)