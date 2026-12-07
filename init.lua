--[[ Beta Security Audit Toolkit — authorized testing only ]]

getgenv().AUDIT_VERSION = getgenv().AUDIT_VERSION or "audit-0.33.0"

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

local PlaceRouter = import("Config/PlaceRouter.lua")
local route = PlaceRouter.resolve(game.PlaceId)
local Config = PlaceRouter.loadConfig(import("Config/Default.lua"), route, import)
local HookUtil = import("Core/HookUtil.lua")
local PlaceProfile = import(route.profileModule)

PlaceProfile.setHookUtil(HookUtil)
PlaceProfile.forceRestoreGameHooks()
if getgenv().BetaAudit and getgenv().BetaAudit.placeProfile then
    pcall(function()
        getgenv().BetaAudit.placeProfile.dispose()
    end)
    getgenv().BetaAudit = nil
end
local Services = import("Core/Services.lua")
local TeamUtil = import("Core/TeamUtil.lua")
local Visibility = import("Core/Visibility.lua")
local PlayerRig = import("Core/PlayerRig.lua")
local ReportLog = import("Core/ReportLog.lua")
local ViewmodelUtil = import("Core/ViewmodelUtil.lua")
local AimUtil = import("Core/AimUtil.lua")
local FireRateHook = import("Core/FireRateHook.lua")
local FirePacing = import("Core/FirePacing.lua")
local CombatRemotes = import("Core/CombatRemotes.lua")
local FirePayloadUtil = import("Core/FirePayloadUtil.lua")
local FireAimPatch = import("Core/FireAimPatch.lua")
local ShotSegment = import("Core/ShotSegment.lua")
local AimTargetCache = import("Core/AimTargetCache.lua")
local AimPredict = import("Core/AimPredict.lua")
local VirtualInput = import("Core/VirtualInput.lua")
local TargetSelect = import("Core/TargetSelect.lua")
local MaterialPresets = import("Core/MaterialPresets.lua")

PlaceProfile.setAimUtil(AimUtil)

local AuditEsp = import("Features/AuditEsp.lua")
local OffScreen = import("Features/OffScreen.lua")
local RecoilPull = import("Features/RecoilPull.lua")
local AimCombat = import("Features/AimCombat.lua")
local WeaponEquip = import("Core/WeaponEquip.lua")
local RapidFire = import("Features/RapidFire.lua")
local WeaponStyle = import("Features/WeaponStyle.lua")
local Chams = import("Features/Chams.lua")
local Crosshair = import("Features/Crosshair.lua")
local BulletTracers = import("Features/BulletTracers.lua")
local Fullbright = import("Features/Fullbright.lua")
local WorldEsp = import("Features/WorldEsp.lua")
local SpeedHud = import("Features/SpeedHud.lua")
local ThirdPerson = import("Features/ThirdPerson.lua")
local Movement = import("Features/Movement.lua")
local FovChanger = import("Features/FovChanger.lua")
local Watermark = import("Features/Watermark.lua")
local AntiAfk = import("Features/AntiAfk.lua")
local UI = import("UI/Linoria.lua")

if route.key == "generic" then
    warn(
        string.format(
            "[Audit] PlaceId %s (%s) is not registered — generic profile (ESP/movement). Add a route in Config/PlaceRouter.lua",
            tostring(game.PlaceId),
            tostring(game.Name)
        )
    )
else
    print("[Audit] place profile:", route.key, route.label, "PlaceId", game.PlaceId)
end
local expected = Config.place and Config.place.expectedPlaceId or 0
if expected ~= 0 and game.PlaceId ~= expected then
    warn(
        string.format(
            "[Audit] PlaceId %s != expected %s for profile %s",
            tostring(game.PlaceId),
            tostring(expected),
            tostring(route.key)
        )
    )
end

local report = ReportLog.new()
local localPlayer = Services.Players.LocalPlayer

local state = {
    config = Config,
    placeRoute = route,
    services = Services,
    placeProfile = PlaceProfile,
    localPlayer = localPlayer,
    team = TeamUtil.new(Services, PlaceProfile, Config),
    visibility = Visibility,
    playerRig = PlayerRig,
    report = report,
    auditEsp = nil,
    aimCombat = nil,
    weaponStyle = nil,
    viewmodelUtil = ViewmodelUtil,
    aimUtil = AimUtil,
    fireRateHook = FireRateHook,
    firePacing = FirePacing,
    hookUtil = HookUtil,
    targetSelect = TargetSelect,
    combatRemotes = CombatRemotes,
    firePayloadUtil = FirePayloadUtil,
    fireAimPatch = FireAimPatch,
    shotSegment = ShotSegment,
    aimTargetCache = AimTargetCache,
    aimPredict = AimPredict,
    virtualInput = VirtualInput,
    materialPresets = MaterialPresets,
    weaponEquip = WeaponEquip,
}

if not Config.movement then
    Config.movement = { speedHud = false }
end
if not Config.camera then
    Config.camera = { forceThirdPerson = false, thirdPersonDistance = 12, fovEnabled = false, fov = 70 }
end
if not Config.ui then
    Config.ui = { watermark = true }
end
if not Config.player then
    Config.player = { antiAfk = false }
end

state.auditEsp = AuditEsp.new(state)
state.aimCombat = AimCombat.new(state)
state.weaponStyle = WeaponStyle.new(state)
state.offScreen = OffScreen.new(state)
state.recoilPull = RecoilPull.new(state)
state.rapidFire = RapidFire.new(state)
state.chams = Chams.new(state)
state.worldEsp = WorldEsp.new(state)
state.speedHud = SpeedHud.new(state)
state.thirdPerson = ThirdPerson.new(state)
state.movementFeat = Movement.new(state)
state.crosshair = Crosshair.new(state)
state.bulletTracers = BulletTracers.new(state)
state.fullbright = Fullbright.new(state)
state.fovChanger = FovChanger.new(state)
state.watermark = Watermark.new(state)
state.antiAfk = AntiAfk.new(state)

local function movementActive()
    local m = Config.movement
    local c = Config.camera
    if m and (m.speedHud or m.walkSpeedBoost or m.jumpBoost) then
        return true
    end
    return c and c.forceThirdPerson == true
end

local function applyFeatures()
    if Config.visual.espEnabled then
        state.auditEsp:start()
    else
        state.auditEsp:stop()
    end
    if Config.visual.offScreen then
        state.offScreen:start()
    else
        state.offScreen:stop()
    end
    if Config.visual.chams then
        state.chams:start()
    else
        state.chams:stop()
    end
    if Config.visual.worldEsp then
        state.worldEsp:start()
    else
        state.worldEsp:stop()
    end
    if movementActive() then
        state.movementFeat:start()
    else
        state.movementFeat:stop()
    end
    if Config.weapon and Config.weapon.enabled then
        state.weaponStyle:start()
    else
        state.weaponStyle:stop()
    end
    if Config.visual.crosshair then
        state.crosshair:start()
    else
        state.crosshair:stop()
    end
    if Config.visual.bulletTracers then
        state.bulletTracers:start()
    else
        state.bulletTracers:stop()
    end
    if Config.visual.fullbright then
        state.fullbright:start()
    else
        state.fullbright:stop()
    end
    if Config.camera and Config.camera.fovEnabled then
        state.fovChanger:start()
    else
        state.fovChanger:stop()
    end
    if Config.ui and Config.ui.watermark then
        state.watermark:start()
    else
        state.watermark:stop()
    end
    if Config.player and Config.player.antiAfk then
        state.antiAfk:start()
    else
        state.antiAfk:stop()
    end
    local a = Config.aim
    if a and (a.aimbot or a.spin or a.drawFov) then
        state.aimCombat:start()
    else
        state.aimCombat:stop()
    end
    if a and a.recoilPull then
        state.recoilPull:start()
    else
        state.recoilPull:stop()
    end
    if a and a.rapidFire then
        state.rapidFire:start()
    else
        state.rapidFire:stop()
    end
    if a and (a.rapidFire or a.recoilPull) then
        pcall(PlaceProfile.ensureWeaponHooks)
    end
    if PlaceProfile.syncNetEventHook then
        pcall(PlaceProfile.syncNetEventHook)
    end
    pcall(CombatRemotes.sync)
end

local function shutdown()
    state.auditEsp:stop()
    state.offScreen:stop()
    state.chams:stop()
    state.worldEsp:stop()
    state.movementFeat:stop()
    state.weaponStyle:stop()
    state.crosshair:stop()
    state.bulletTracers:stop()
    state.fullbright:stop()
    state.fovChanger:stop()
    state.watermark:stop()
    state.antiAfk:stop()
    state.aimCombat:stop()
    state.recoilPull:stop()
    state.rapidFire:stop()
    if PlaceProfile.dispose then
        pcall(PlaceProfile.dispose)
    end
    getgenv().BetaAudit = nil
end

state.applyFeatures = applyFeatures
state.ui = UI.build({
    state = state,
    onUnload = shutdown,
    applyFeatures = applyFeatures,
})

getgenv().BetaAudit = state

applyFeatures()

report:add("Session", "Audit toolkit loaded " .. tostring(getgenv().AUDIT_VERSION))
print(
    "[Audit] loaded",
    Config.place.gameName,
    "PlaceId",
    game.PlaceId,
    "hooks predict=",
    tostring(PlaceProfile._predictHooked),
    "(lazy; Fire hook when silent aim on)"
)