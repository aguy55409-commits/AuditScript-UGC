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
    local AimRight = Tabs.Aim:AddRightGroupbox("Silent / trigger")
    AimRight:AddToggle("SilentAim", {
        Text = "Silent aim (redirect shots in FOV)",
        Default = state.config.aim.silent,
    })
    AimRight:AddSlider("SilentFov", {
        Text = "Silent FOV",
        Default = state.config.aim.silentFov or 90,
        Min = 15,
        Max = 360,
        Rounding = 0,
    })
    AimRight:AddToggle("SilentVisibleOnly", {
        Text = "Silent visible only",
        Default = state.config.aim.silentVisibleOnly,
    })
    AimRight:AddToggle("Triggerbot", {
        Text = "Triggerbot",
        Default = state.config.aim.trigger,
    })
    AimRight:AddSlider("TriggerFov", {
        Text = "Trigger FOV",
        Default = state.config.aim.triggerFov or 6,
        Min = 1,
        Max = 45,
        Rounding = 1,
    })
    AimRight:AddToggle("TriggerVisibleOnly", {
        Text = "Trigger visible only",
        Default = state.config.aim.triggerVisibleOnly,
    })
    AimRight:AddSlider("TriggerCooldown", {
        Text = "Trigger delay",
        Default = (state.config.aim.triggerCooldown or 0.12) * 100,
        Min = 50,
        Max = 500,
        Rounding = 0,
        Suffix = "ms",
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
            aim.silent = toggleVal("SilentAim", aim.silent)
            aim.silentFov = optVal("SilentFov", aim.silentFov)
            aim.silentVisibleOnly = toggleVal("SilentVisibleOnly", aim.silentVisibleOnly)
            aim.drawFov = toggleVal("DrawFov", aim.drawFov)
            aim.trigger = toggleVal("Triggerbot", aim.trigger)
            aim.triggerFov = optVal("TriggerFov", aim.triggerFov)
            aim.triggerVisibleOnly = toggleVal("TriggerVisibleOnly", aim.triggerVisibleOnly)
            aim.spin = toggleVal("Spin", aim.spin)
            aim.spinSpeed = optVal("SpinSpeed", aim.spinSpeed)
            aim.triggerCooldown = (optVal("TriggerCooldown", (aim.triggerCooldown or 0.12) * 100) or 120) / 100
            local part = optVal("AimPart", aim.aimPart)
            if type(part) == "string" then
                aim.aimPart = part
            end
        end
        c.team.enabled = toggleVal("TeamCheckVis", c.team.enabled)
        c.visual.espEnabled = toggleVal("AuditEsp", c.visual.espEnabled)
        c.visual.skeleton = toggleVal("SkeletonEsp", c.visual.skeleton)
        c.visual.headDot = toggleVal("HeadDot", c.visual.headDot)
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
        "SilentAim",
        "SilentVisibleOnly",
        "DrawFov",
        "Triggerbot",
        "TriggerVisibleOnly",
        "Spin",
        "AuditEsp",
        "SkeletonEsp",
        "HeadDot",
        "TeamCheckVis",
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
            "SilentFov",
            "AimbotSmooth",
            "TriggerFov",
            "TriggerCooldown",
            "AimPart",
            "SpinSpeed",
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