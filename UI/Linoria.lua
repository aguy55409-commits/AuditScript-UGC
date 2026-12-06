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
        Text = "No spread (zero bloom on shot)",
        Default = state.config.aim.noSpread,
    })

    local RageBox = Tabs.Aim:AddLeftGroupbox("Ragebot")
    RageBox:AddToggle("Rage", {
        Text = "Ragebot",
        Default = state.config.aim.rage,
    })
    RageBox:AddSlider("RageFov", {
        Text = "Rage FOV",
        Default = state.config.aim.rageFov or 360,
        Min = 30,
        Max = 360,
        Rounding = 0,
    })
    RageBox:AddToggle("RageAutoShoot", {
        Text = "Auto shoot",
        Default = state.config.aim.rageAutoShoot ~= false,
    })
    RageBox:AddSlider("RageShootRate", {
        Text = "Auto shoot rate",
        Default = (state.config.aim.rageShootRate or 0.09) * 1000,
        Min = 40,
        Max = 250,
        Rounding = 0,
        Suffix = "ms",
    })
    RageBox:AddToggle("Wallbang", {
        Text = "Wallbang (no LOS check)",
        Default = state.config.aim.wallbang,
    })
    RageBox:AddToggle("WallbangOnly", {
        Text = "Wallbang only (hidden targets)",
        Default = state.config.aim.wallbangOnly,
    })

    local AimRight = Tabs.Aim:AddRightGroupbox("Movement")
    AimRight:AddToggle("Bhop", {
        Text = "Auto bhop (hold Space)",
        Default = state.config.movement and state.config.movement.bhop,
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

    local WorldBox = Tabs.Visuals:AddRightGroupbox("World")
    WorldBox:AddToggle("Tracers", {
        Text = "Bullet tracers",
        Default = state.config.tracers.enabled,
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
    WeaponBox:AddDropdown("WeaponMaterial", {
        Text = "Material",
        Default = state.config.weapon.material or "Neon",
        Values = {
            "Default",
            "Neon",
            "Glass",
            "ForceField",
            "SmoothPlastic",
            "Metal",
        },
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
            aim.rage = toggleVal("Rage", aim.rage)
            aim.rageFov = optVal("RageFov", aim.rageFov)
            aim.rageAutoShoot = toggleVal("RageAutoShoot", aim.rageAutoShoot)
            aim.rageShootRate = (optVal("RageShootRate", (aim.rageShootRate or 0.09) * 1000) or 90) / 1000
            aim.wallbang = toggleVal("Wallbang", aim.wallbang)
            aim.wallbangOnly = toggleVal("WallbangOnly", aim.wallbangOnly)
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
        if not c.movement then
            c.movement = { bhop = false }
        end
        c.movement.bhop = toggleVal("Bhop", c.movement.bhop)
        local tr = c.tracers
        tr.enabled = toggleVal("Tracers", tr.enabled)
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
        "Rage",
        "RageAutoShoot",
        "Wallbang",
        "WallbangOnly",
        "Bhop",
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
            "RageFov",
            "RageShootRate",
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