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
        Text = "No spread",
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
        Text = "Enable chams",
        Default = state.config.visual.chams,
    })
    ChamBox:AddDropdown("ChamStyle", {
        Text = "Style",
        Default = state.config.visual.chamStyle or "Highlight",
        Values = { "Highlight", "Material", "Hybrid" },
    })
    local bodyMats = {}
    for _, name in ipairs(matList) do
        if name ~= "Highlight" and name ~= "Default" then
            table.insert(bodyMats, name)
        end
    end
    ChamBox:AddDropdown("ChamFillMaterial", {
        Text = "Body material",
        Default = state.config.visual.chamFillMaterial or "Neon",
        Values = bodyMats,
    })
    ChamBox:AddSlider("ChamFill", {
        Text = "Highlight fill",
        Default = (state.config.visual.chamFill or 0.55) * 100,
        Min = 0,
        Max = 95,
        Rounding = 0,
        Suffix = "%",
    })
    ChamBox:AddSlider("ChamPartTrans", {
        Text = "Part transparency",
        Default = (state.config.visual.chamPartTransparency or 0.45) * 100,
        Min = 0,
        Max = 95,
        Rounding = 0,
        Suffix = "%",
    })
    ChamBox:AddSlider("ChamOutline", {
        Text = "Outline",
        Default = (state.config.visual.chamOutline or 0) * 100,
        Min = 0,
        Max = 100,
        Rounding = 0,
        Suffix = "%",
    })
    ChamBox:AddSlider("ChamReflectance", {
        Text = "Reflectance",
        Default = (state.config.visual.chamReflectance or 0.15) * 100,
        Min = 0,
        Max = 100,
        Rounding = 0,
        Suffix = "%",
    })
    ChamBox:AddToggle("ChamThroughWalls", {
        Text = "Through walls",
        Default = state.config.visual.chamThroughWalls ~= false,
    })
    ChamBox:AddToggle("ChamTeamColor", {
        Text = "Use team color",
        Default = state.config.visual.chamUseTeamColor ~= false,
    })
    ChamBox:AddToggle("ChamMatTint", {
        Text = "Material tint preset",
        Default = state.config.visual.chamMaterialTint ~= false,
    })
    ChamBox:AddSlider("ChamColorR", {
        Text = "Fill R",
        Default = state.config.visual.chamColorR or 255,
        Min = 0,
        Max = 255,
        Rounding = 0,
    })
    ChamBox:AddSlider("ChamColorG", {
        Text = "Fill G",
        Default = state.config.visual.chamColorG or 90,
        Min = 0,
        Max = 255,
        Rounding = 0,
    })
    ChamBox:AddSlider("ChamColorB", {
        Text = "Fill B",
        Default = state.config.visual.chamColorB or 90,
        Min = 0,
        Max = 255,
        Rounding = 0,
    })

    local WeaponBox = Tabs.Visuals:AddRightGroupbox("Weapon material")
    WeaponBox:AddToggle("WeaponStyle", {
        Text = "Enable",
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
        c.visual.chamStyle = optVal("ChamStyle", c.visual.chamStyle or "Highlight")
        c.visual.chamFillMaterial = optVal("ChamFillMaterial", c.visual.chamFillMaterial or "Neon")
        c.visual.chamMaterial = c.visual.chamFillMaterial
        c.visual.chamFill = (optVal("ChamFill", (c.visual.chamFill or 0.55) * 100) or 55) / 100
        c.visual.chamPartTransparency = (optVal("ChamPartTrans", (c.visual.chamPartTransparency or 0.45) * 100) or 45) / 100
        c.visual.chamOutline = (optVal("ChamOutline", (c.visual.chamOutline or 0) * 100) or 0) / 100
        c.visual.chamReflectance = (optVal("ChamReflectance", (c.visual.chamReflectance or 0.15) * 100) or 15) / 100
        c.visual.chamThroughWalls = toggleVal("ChamThroughWalls", c.visual.chamThroughWalls)
        c.visual.chamUseTeamColor = toggleVal("ChamTeamColor", c.visual.chamUseTeamColor ~= false)
        c.visual.chamMaterialTint = toggleVal("ChamMatTint", c.visual.chamMaterialTint ~= false)
        c.visual.chamColorR = optVal("ChamColorR", c.visual.chamColorR or 255)
        c.visual.chamColorG = optVal("ChamColorG", c.visual.chamColorG or 90)
        c.visual.chamColorB = optVal("ChamColorB", c.visual.chamColorB or 90)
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
        "ChamTeamColor",
        "ChamMatTint",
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
            "ChamStyle",
            "ChamFillMaterial",
            "ChamFill",
            "ChamPartTrans",
            "ChamOutline",
            "ChamReflectance",
            "ChamColorR",
            "ChamColorG",
            "ChamColorB",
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