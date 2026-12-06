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
    AimBox:AddToggle("NoSpread", {
        Text = "No spread (WeaponStats bloom + look)",
        Default = state.config.aim.noSpread,
    })
    AimBox:AddToggle("RecoilPull", {
        Text = "Recoil pull",
        Default = state.config.aim.recoilPull,
    })
    AimBox:AddSlider("RecoilPullStrength", {
        Text = "Pull strength",
        Default = (state.config.aim.recoilPullStrength or 0.82) * 100,
        Min = 20,
        Max = 100,
        Rounding = 0,
        Suffix = "%",
    })
    AimBox:AddSlider("RecoilPullSpeed", {
        Text = "Pull speed",
        Default = state.config.aim.recoilPullSpeed or 22,
        Min = 6,
        Max = 60,
        Rounding = 0,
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
    local chamMats = (state.materialPresets and state.materialPresets.NAMES)
        or { "Highlight", "Neon", "Glass", "ForceField" }
    EspBox:AddToggle("Chams", {
        Text = "Chams",
        Default = state.config.visual.chams,
    })
    EspBox:AddDropdown("ChamMaterial", {
        Text = "Cham material",
        Default = state.config.visual.chamMaterial or "Highlight",
        Values = chamMats,
    })
    EspBox:AddSlider("ChamFill", {
        Text = "Cham fill / opacity",
        Default = (state.config.visual.chamFill or 0.55) * 100,
        Min = 0,
        Max = 95,
        Rounding = 0,
        Suffix = "%",
    })
    EspBox:AddToggle("ChamThroughWalls", {
        Text = "Outline through walls",
        Default = state.config.visual.chamThroughWalls ~= false,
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

    local WeaponBox = Tabs.Visuals:AddRightGroupbox("Weapon")
    WeaponBox:AddToggle("WeaponStyle", {
        Text = "Weapon material / transparency",
        Default = state.config.weapon.enabled,
    })
    local wpnMats = (state.materialPresets and state.materialPresets.WEAPON_NAMES)
        or { "Default", "Neon", "Glass", "ForceField", "Metal" }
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
            aim.noSpread = toggleVal("NoSpread", aim.noSpread)
            aim.recoilPull = toggleVal("RecoilPull", aim.recoilPull)
            aim.recoilPullStrength = (optVal("RecoilPullStrength", (aim.recoilPullStrength or 0.82) * 100) or 82) / 100
            aim.recoilPullSpeed = optVal("RecoilPullSpeed", aim.recoilPullSpeed or 22)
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
        "NoSpread",
        "RecoilPull",
        "SpeedHud",
        "Chams",
        "ChamThroughWalls",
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
            "ChamMaterial",
            "ChamFill",
            "CrosshairSize",
            "CrosshairGap",
            "TracerDuration",
            "TracerLength",
            "WeaponMaterial",
            "WeaponTransparency",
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