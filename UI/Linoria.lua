local LINORIA = "https://raw.githubusercontent.com/violin-suzutsuki/LinoriaLib/main/"

local function httpGet(url)
    if game.HttpGet then
        return game:HttpGet(url)
    end
    return game:HttpGetAsync(url)
end

local UI = {}

function UI.build(ctx)
    local state = ctx.state
    local applyFeatures = ctx.applyFeatures
    local onUnload = ctx.onUnload

    local Library = loadstring(httpGet(LINORIA .. "Library.lua"))()

    local Window = Library:CreateWindow({
        Title = "Audit · " .. tostring(getgenv().AUDIT_VERSION or "0.1"),
        Center = true,
        AutoShow = true,
        TabPadding = 8,
        MenuFadeTime = 0.2,
    })

    local Tabs = {
        Aim = Window:AddTab("Aim"),
        Visuals = Window:AddTab("Visuals"),
    }

    local AimBox = Tabs.Aim:AddLeftGroupbox("Aimbot")
    AimBox:AddToggle("Aimbot", {
        Text = "Aimbot",
        Default = state.config.aim.aimbot,
    })
    AimBox:AddSlider("AimbotFov", {
        Text = "Aimbot FOV",
        Default = state.config.aim.aimbotFov or 90,
        Min = 15,
        Max = 360,
        Rounding = 0,
    })
    AimBox:AddToggle("DrawFov", {
        Text = "Draw FOV circles",
        Default = state.config.aim.drawFov == true,
    })
    AimBox:AddSlider("AimbotSmooth", {
        Text = "Smooth",
        Default = state.config.aim.aimbotSmooth or 14,
        Min = 1,
        Max = 50,
        Rounding = 0,
    })
    AimBox:AddToggle("AimVisibleOnly", {
        Text = "Visible only",
        Default = state.config.aim.aimVisibleOnly,
    })
    AimBox:AddDropdown("AimPart", {
        Text = "Target part",
        Default = state.config.aim.aimPart or "Head",
        Values = { "Head", "Torso", "HumanoidRootPart" },
    })
    local RecoilBox = Tabs.Aim:AddLeftGroupbox("Recoil")
    RecoilBox:AddToggle("RecoilPull", {
        Text = "Recoil pull (pulldown)",
        Default = state.config.aim.recoilPull,
    })
    RecoilBox:AddSlider("RecoilPullStrength", {
        Text = "Pull strength",
        Default = (state.config.aim.recoilPullStrength or 0.82) * 100,
        Min = 20,
        Max = 100,
        Rounding = 0,
        Suffix = "%",
    })
    RecoilBox:AddSlider("RecoilPullSpeed", {
        Text = "Pull speed",
        Default = state.config.aim.recoilPullSpeed or 22,
        Min = 6,
        Max = 60,
        Rounding = 0,
    })

    local WallbangBox = Tabs.Aim:AddLeftGroupbox("Wallbang")
    WallbangBox:AddToggle("Wallbang", {
        Text = "Wallbang",
        Default = state.config.aim.wallbang,
    })
    WallbangBox:AddSlider("WallbangFov", {
        Text = "Wallbang FOV",
        Default = state.config.aim.wallbangFov or 90,
        Min = 20,
        Max = 360,
        Rounding = 0,
    })
    WallbangBox:AddToggle("WallbangOnly", {
        Text = "Hidden targets only",
        Default = state.config.aim.wallbangOnly,
    })
    WallbangBox:AddToggle("WallbangPenetrate", {
        Text = "Penetrate raycast (client)",
        Default = state.config.aim.wallbangPenetrate ~= false,
    })

    local RapidBox = Tabs.Aim:AddLeftGroupbox("Rapid fire")
    RapidBox:AddToggle("RapidFire", {
        Text = "Rapid fire",
        Default = state.config.aim.rapidFire,
    })
    RapidBox:AddSlider("RapidFireRate", {
        Text = "Shots per second",
        Default = state.config.aim.rapidFireRate or 22,
        Min = 6,
        Max = 45,
        Rounding = 0,
    })
    RapidBox:AddToggle("RapidFireMacro", {
        Text = "Extra predict while holding fire",
        Default = state.config.aim.rapidFireMacro ~= false,
    })

    local AimRight = Tabs.Aim:AddRightGroupbox("Misc")
    AimRight:AddToggle("SpeedHud", {
        Text = "Speed readout",
        Default = state.config.movement and state.config.movement.speedHud,
    })
    AimRight:AddToggle("Spin", {
        Text = "Spin",
        Default = state.config.aim.spin,
    })
    AimRight:AddSlider("SpinSpeed", {
        Text = "Spin speed",
        Default = state.config.aim.spinSpeed or 24,
        Min = 4,
        Max = 48,
        Rounding = 0,
    })

    Tabs.Aim:AddRightGroupbox("Script"):AddButton({
        Text = "Unload",
        Func = function()
            pcall(function()
                Library:Unload()
            end)
            if onUnload then
                onUnload()
            end
        end,
    })

    local EspBox = Tabs.Visuals:AddLeftGroupbox("ESP")
    EspBox:AddToggle("AuditEsp", {
        Text = "ESP",
        Default = state.config.visual.espEnabled,
    })
    EspBox:AddToggle("SkeletonEsp", {
        Text = "Skeleton",
        Default = state.config.visual.skeleton ~= false,
    })
    EspBox:AddToggle("HeadDot", {
        Text = "Head dot",
        Default = state.config.visual.headDot ~= false,
    })
    EspBox:AddToggle("TeamCheckVis", {
        Text = "Team check",
        Default = state.config.team.enabled ~= false,
    })
    EspBox:AddToggle("OffScreen", {
        Text = "Off-screen indicators",
        Default = state.config.visual.offScreen,
    })
    EspBox:AddToggle("Crosshair", {
        Text = "Custom crosshair",
        Default = state.config.visual.crosshair,
    })
    EspBox:AddSlider("CrosshairSize", {
        Text = "Crosshair size",
        Default = state.config.visual.crosshairSize or 6,
        Min = 2,
        Max = 24,
        Rounding = 0,
    })
    EspBox:AddSlider("CrosshairGap", {
        Text = "Crosshair gap",
        Default = state.config.visual.crosshairGap or 4,
        Min = 0,
        Max = 20,
        Rounding = 0,
    })
    EspBox:AddToggle("Fullbright", {
        Text = "Fullbright",
        Default = state.config.visual.fullbright,
    })
    EspBox:AddToggle("WorldEsp", {
        Text = "World ESP (bomb/site)",
        Default = state.config.visual.worldEsp,
    })

    local WorldBox = Tabs.Visuals:AddRightGroupbox("World")
    WorldBox:AddToggle("Tracers", {
        Text = "Bullet tracers",
        Default = state.config.tracers.enabled,
    })
    WorldBox:AddToggle("MuzzleTracers", {
        Text = "Muzzle-aligned tracers",
        Default = state.config.tracers.muzzleAligned ~= false,
    })
    WorldBox:AddSlider("TracerDuration", {
        Text = "Tracer life",
        Default = (state.config.tracers.duration or 0.4) * 100,
        Min = 10,
        Max = 120,
        Rounding = 0,
        Suffix = "cs",
    })
    WorldBox:AddSlider("TracerLength", {
        Text = "Tracer length",
        Default = state.config.tracers.length or 450,
        Min = 80,
        Max = 900,
        Rounding = 0,
        Suffix = "st",
    })

    local matList = (state.materialPresets and state.materialPresets.ALL)
        or { "Default", "Highlight", "Neon", "Glass", "ForceField", "Metal" }

    local ChamBox = Tabs.Visuals:AddRightGroupbox("Chams")
    ChamBox:AddToggle("Chams", {
        Text = "Chams",
        Default = state.config.visual.chams,
    })
    ChamBox:AddDropdown("ChamMaterial", {
        Text = "Material",
        Default = state.config.visual.chamMaterial or "Highlight",
        Values = matList,
    })
    ChamBox:AddSlider("ChamFill", {
        Text = "Fill / opacity",
        Default = (state.config.visual.chamFill or 0.55) * 100,
        Min = 0,
        Max = 95,
        Rounding = 0,
        Suffix = "%",
    })
    ChamBox:AddToggle("ChamThroughWalls", {
        Text = "Through walls",
        Default = state.config.visual.chamThroughWalls ~= false,
    })

    local WeaponBox = Tabs.Visuals:AddRightGroupbox("Viewmodel")
    WeaponBox:AddToggle("WeaponStyle", {
        Text = "Weapon style",
        Default = state.config.weapon.enabled,
    })
    local wpnMats = {}
    for _, name in ipairs(matList) do
        if name ~= "Highlight" then
            table.insert(wpnMats, name)
        end
    end
    WeaponBox:AddDropdown("WeaponMaterial", {
        Text = "Material",
        Default = state.config.weapon.material or "Neon",
        Values = wpnMats,
    })
    WeaponBox:AddSlider("WeaponTransparency", {
        Text = "Transparency",
        Default = (state.config.weapon.transparency or 0) * 100,
        Min = 0,
        Max = 100,
        Rounding = 0,
        Suffix = "%",
    })
    WeaponBox:AddToggle("WeaponCustomColor", {
        Text = "Custom color",
        Default = state.config.weapon.useCustomColor == true,
    })
    WeaponBox:AddSlider("WeaponColorR", {
        Text = "Color R",
        Default = state.config.weapon.colorR or 120,
        Min = 0,
        Max = 255,
        Rounding = 0,
    })
    WeaponBox:AddSlider("WeaponColorG", {
        Text = "Color G",
        Default = state.config.weapon.colorG or 220,
        Min = 0,
        Max = 255,
        Rounding = 0,
    })
    WeaponBox:AddSlider("WeaponColorB", {
        Text = "Color B",
        Default = state.config.weapon.colorB or 255,
        Min = 0,
        Max = 255,
        Rounding = 0,
    })
    local function toggleVal(name, default)
        local T = rawget(_G, "Toggles") or Toggles
        if T and T[name] then
            return T[name].Value
        end
        return default
    end

    local function optVal(name, default)
        local O = rawget(_G, "Options") or Options
        if O and O[name] then
            return O[name].Value
        end
        return default
    end

    local function syncAll()
        local c = state.config
        local aim = c.aim
        if aim then
            aim.aimbot = toggleVal("Aimbot", aim.aimbot)
            aim.aimbotFov = optVal("AimbotFov", aim.aimbotFov)
            aim.aimbotSmooth = optVal("AimbotSmooth", aim.aimbotSmooth)
            aim.aimVisibleOnly = toggleVal("AimVisibleOnly", aim.aimVisibleOnly)
            aim.drawFov = toggleVal("DrawFov", aim.drawFov)
            aim.spin = toggleVal("Spin", aim.spin)
            aim.spinSpeed = optVal("SpinSpeed", aim.spinSpeed)
            aim.recoilPull = toggleVal("RecoilPull", aim.recoilPull)
            aim.recoilPullStrength = (optVal("RecoilPullStrength", (aim.recoilPullStrength or 0.82) * 100) or 82) / 100
            aim.recoilPullSpeed = optVal("RecoilPullSpeed", aim.recoilPullSpeed or 22)
            aim.wallbang = toggleVal("Wallbang", aim.wallbang)
            aim.wallbangFov = optVal("WallbangFov", aim.wallbangFov or 90)
            aim.wallbangOnly = toggleVal("WallbangOnly", aim.wallbangOnly)
            aim.wallbangPenetrate = toggleVal("WallbangPenetrate", aim.wallbangPenetrate ~= false)
            aim.rapidFire = toggleVal("RapidFire", aim.rapidFire)
            aim.rapidFireRate = optVal("RapidFireRate", aim.rapidFireRate or 22)
            aim.rapidFireMacro = toggleVal("RapidFireMacro", aim.rapidFireMacro ~= false)
            local part = optVal("AimPart", aim.aimPart)
            if type(part) == "string" then
                aim.aimPart = part
            end
        end
        c.team.enabled = toggleVal("TeamCheckVis", c.team.enabled)
        c.visual.espEnabled = toggleVal("AuditEsp", c.visual.espEnabled)
        c.visual.skeleton = toggleVal("SkeletonEsp", c.visual.skeleton)
        c.visual.headDot = toggleVal("HeadDot", c.visual.headDot)
        c.visual.offScreen = toggleVal("OffScreen", c.visual.offScreen)
        c.visual.chams = toggleVal("Chams", c.visual.chams)
        c.visual.chamMaterial = optVal("ChamMaterial", c.visual.chamMaterial or "Highlight")
        c.visual.chamFill = (optVal("ChamFill", (c.visual.chamFill or 0.55) * 100) or 55) / 100
        c.visual.chamThroughWalls = toggleVal("ChamThroughWalls", c.visual.chamThroughWalls)
        c.visual.crosshair = toggleVal("Crosshair", c.visual.crosshair)
        c.visual.crosshairSize = optVal("CrosshairSize", c.visual.crosshairSize or 6)
        c.visual.crosshairGap = optVal("CrosshairGap", c.visual.crosshairGap or 4)
        c.visual.fullbright = toggleVal("Fullbright", c.visual.fullbright)
        c.visual.worldEsp = toggleVal("WorldEsp", c.visual.worldEsp)
        if not c.movement then
            c.movement = { speedHud = false }
        end
        c.movement.speedHud = toggleVal("SpeedHud", c.movement.speedHud)
        local tr = c.tracers
        tr.enabled = toggleVal("Tracers", tr.enabled)
        tr.muzzleAligned = toggleVal("MuzzleTracers", tr.muzzleAligned ~= false)
        tr.duration = (optVal("TracerDuration", (tr.duration or 0.4) * 100) or 40) / 100
        tr.length = optVal("TracerLength", tr.length or 450)
        local wpn = c.weapon
        if wpn then
            wpn.enabled = toggleVal("WeaponStyle", wpn.enabled)
            wpn.material = optVal("WeaponMaterial", wpn.material or "Neon")
            wpn.transparency = (optVal("WeaponTransparency", (wpn.transparency or 0) * 100) or 0) / 100
            wpn.useCustomColor = toggleVal("WeaponCustomColor", wpn.useCustomColor == true)
            wpn.colorR = optVal("WeaponColorR", wpn.colorR or 120)
            wpn.colorG = optVal("WeaponColorG", wpn.colorG or 220)
            wpn.colorB = optVal("WeaponColorB", wpn.colorB or 255)
        end
        if applyFeatures then
            applyFeatures()
        end
    end

    local bindNames = {
        "Aimbot",
        "AimVisibleOnly",
        "DrawFov",
        "Spin",
        "RecoilPull",
        "Wallbang",
        "WallbangOnly",
        "WallbangPenetrate",
        "RapidFire",
        "RapidFireMacro",
        "SpeedHud",
        "Chams",
        "ChamThroughWalls",
        "WeaponCustomColor",
        "Crosshair",
        "Fullbright",
        "WorldEsp",
        "MuzzleTracers",
        "AuditEsp",
        "SkeletonEsp",
        "HeadDot",
        "TeamCheckVis",
        "OffScreen",
        "Tracers",
        "WeaponStyle",
    }
    local T = rawget(_G, "Toggles") or Toggles
    if T then
        for _, name in ipairs(bindNames) do
            if T[name] then
                T[name]:OnChanged(syncAll)
            end
        end
    end
    local O = rawget(_G, "Options") or Options
    if O then
        for _, name in ipairs({
            "AimbotFov",
            "AimbotSmooth",
            "AimPart",
            "SpinSpeed",
            "RecoilPullStrength",
            "RecoilPullSpeed",
            "WallbangFov",
            "RapidFireRate",
            "ChamMaterial",
            "ChamFill",
            "WeaponTransparency",
            "WeaponColorR",
            "WeaponColorG",
            "WeaponColorB",
            "CrosshairSize",
            "CrosshairGap",
            "TracerDuration",
            "TracerLength",
            "WeaponMaterial",
        }) do
            if O[name] then
                O[name]:OnChanged(syncAll)
            end
        end
    end
    syncAll()

    return { library = Library, window = Window }
end

return UI