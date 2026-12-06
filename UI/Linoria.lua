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
    local SaveManager = loadstring(httpGet(LINORIA .. "addons/SaveManager.lua"))()

    local Window = Library:CreateWindow({
        Title = "Audit · " .. tostring(getgenv().AUDIT_VERSION or "0.1"),
        Center = true,
        AutoShow = true,
        TabPadding = 8,
        MenuFadeTime = 0.2,
    })

    local Tabs = {
        Aim = Window:AddTab("Aim"),
        Movement = Window:AddTab("Movement"),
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

    local SilentBox = Tabs.Aim:AddLeftGroupbox("Silent aim")
    SilentBox:AddToggle("SilentAim", {
        Text = "Silent aim (server aimDir)",
        Default = state.config.aim.silentAim,
    })
    SilentBox:AddSlider("SilentAimFov", {
        Text = "Silent FOV",
        Default = state.config.aim.silentAimFov or 120,
        Min = 15,
        Max = 360,
        Rounding = 0,
    })
    SilentBox:AddToggle("SilentVisibleOnly", {
        Text = "Silent visible only",
        Default = state.config.aim.silentVisibleOnly == true,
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

    local MoveBox = Tabs.Movement:AddLeftGroupbox("HUD & speed")
    MoveBox:AddToggle("SpeedHud", {
        Text = "Speed readout",
        Default = state.config.movement and state.config.movement.speedHud,
    })
    MoveBox:AddToggle("WalkSpeedBoost", {
        Text = "WalkSpeed override",
        Default = state.config.movement.walkSpeedBoost,
    })
    MoveBox:AddSlider("WalkSpeed", {
        Text = "Walk speed",
        Default = state.config.movement.walkSpeed or 24,
        Min = 8,
        Max = 80,
        Rounding = 0,
    })
    MoveBox:AddToggle("JumpBoost", {
        Text = "JumpPower override",
        Default = state.config.movement.jumpBoost,
    })
    MoveBox:AddSlider("JumpPower", {
        Text = "Jump power",
        Default = state.config.movement.jumpPower or 50,
        Min = 20,
        Max = 120,
        Rounding = 0,
    })

    local CamBox = Tabs.Movement:AddRightGroupbox("Camera")
    CamBox:AddToggle("ForceThirdPerson", {
        Text = "Third person",
        Default = state.config.camera and state.config.camera.forceThirdPerson,
    })
    CamBox:AddSlider("ThirdPersonDistance", {
        Text = "Camera distance",
        Default = (state.config.camera and state.config.camera.thirdPersonDistance) or 12,
        Min = 4,
        Max = 24,
        Rounding = 0,
    })
    CamBox:AddSlider("ShoulderHeight", {
        Text = "Shoulder height",
        Default = ((state.config.camera and state.config.camera.shoulderHeight) or 1.25) * 100,
        Min = 50,
        Max = 250,
        Rounding = 0,
        Suffix = "%",
    })

    local BacktrackBox = Tabs.Aim:AddRightGroupbox("Backtrack")
    BacktrackBox:AddToggle("Backtrack", {
        Text = "Backtrack ghost (green)",
        Default = state.config.aim.backtrack == true,
    })
    BacktrackBox:AddSlider("BacktrackMs", {
        Text = "History (ms)",
        Default = state.config.aim.backtrackMs or 180,
        Min = 40,
        Max = 400,
        Rounding = 0,
    })
    BacktrackBox:AddToggle("BacktrackAim", {
        Text = "Hits count (patch Fire)",
        Default = state.config.aim.backtrackAim ~= false,
    })

    local TriggerBox = Tabs.Aim:AddRightGroupbox("Triggerbot")
    TriggerBox:AddToggle("Triggerbot", {
        Text = "Triggerbot (virtual LMB)",
        Default = state.config.aim.triggerbot == true,
    })
    TriggerBox:AddSlider("TriggerbotDelay", {
        Text = "Throttle (0 = instant)",
        Default = state.config.aim.triggerbotDelayMs or 0,
        Min = 0,
        Max = 500,
        Rounding = 0,
    })
    TriggerBox:AddSlider("TriggerbotFov", {
        Text = "Detection FOV",
        Default = state.config.aim.triggerbotFovDeg or 22,
        Min = 2,
        Max = 45,
        Rounding = 0,
        Suffix = "°",
    })
    TriggerBox:AddSlider("TriggerbotMaxDistance", {
        Text = "Max distance",
        Default = state.config.aim.triggerbotMaxDistance or 650,
        Min = 50,
        Max = 2500,
        Rounding = 0,
    })
    TriggerBox:AddToggle("TriggerbotVisibleOnly", {
        Text = "Visible only",
        Default = state.config.aim.triggerbotVisibleOnly ~= false,
    })
    TriggerBox:AddDropdown("TriggerbotActivation", {
        Text = "Active when",
        Default = state.config.aim.triggerbotActivation or "Always",
        Values = { "Always", "Mouse2", "LeftShift", "LeftAlt", "E" },
    })

    local AimRight = Tabs.Aim:AddRightGroupbox("Misc")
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

    local autoloadName = "default"
    local saveScheduled = false

    local function persistAutoload()
        if not SaveManager or not SaveManager.Save then
            return
        end
        if typeof(writefile) ~= "function" then
            return
        end
        local name = autoloadName
        local path = SaveManager.Folder .. "/settings/autoload.txt"
        if isfile and isfile(path) then
            local raw = readfile(path)
            if type(raw) == "string" and raw:gsub("%s+", "") ~= "" then
                name = raw:gsub("%s+", "")
            end
        end
        pcall(function()
            SaveManager:Save(name)
        end)
    end

    local function schedulePersist()
        if saveScheduled then
            return
        end
        saveScheduled = true
        task.delay(0.4, function()
            saveScheduled = false
            persistAutoload()
        end)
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
            aim.silentAim = toggleVal("SilentAim", aim.silentAim)
            aim.silentAimFov = optVal("SilentAimFov", aim.silentAimFov or 120)
            aim.silentVisibleOnly = toggleVal("SilentVisibleOnly", aim.silentVisibleOnly)
            aim.backtrack = toggleVal("Backtrack", aim.backtrack)
            aim.backtrackMs = optVal("BacktrackMs", aim.backtrackMs or 180)
            aim.backtrackAim = toggleVal("BacktrackAim", aim.backtrackAim ~= false)
            aim.triggerbot = toggleVal("Triggerbot", aim.triggerbot)
            aim.triggerbotDelayMs = optVal("TriggerbotDelay", aim.triggerbotDelayMs or 0)
            aim.triggerbotFovDeg = optVal("TriggerbotFov", aim.triggerbotFovDeg or 22)
            aim.triggerbotMaxDistance = optVal("TriggerbotMaxDistance", aim.triggerbotMaxDistance or 650)
            aim.triggerbotVisibleOnly = toggleVal("TriggerbotVisibleOnly", aim.triggerbotVisibleOnly == true)
            local act = optVal("TriggerbotActivation", aim.triggerbotActivation or "Always")
            if type(act) == "string" then
                aim.triggerbotActivation = act
            end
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
        if not c.camera then
            c.camera = { forceThirdPerson = false, thirdPersonDistance = 12 }
        end
        c.movement.speedHud = toggleVal("SpeedHud", c.movement.speedHud)
        c.movement.walkSpeedBoost = toggleVal("WalkSpeedBoost", c.movement.walkSpeedBoost)
        c.movement.walkSpeed = optVal("WalkSpeed", c.movement.walkSpeed or 24)
        c.movement.jumpBoost = toggleVal("JumpBoost", c.movement.jumpBoost)
        c.movement.jumpPower = optVal("JumpPower", c.movement.jumpPower or 50)
        c.camera.forceThirdPerson = toggleVal("ForceThirdPerson", c.camera.forceThirdPerson)
        c.camera.thirdPersonDistance = optVal("ThirdPersonDistance", c.camera.thirdPersonDistance or 12)
        c.camera.shoulderHeight = (optVal("ShoulderHeight", (c.camera.shoulderHeight or 1.25) * 100) or 125) / 100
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
        schedulePersist()
    end

    SaveManager:SetLibrary(Library)
    SaveManager:IgnoreThemeSettings()
    SaveManager:SetFolder("AuditScript-UGC")

    local SettingsTab = Window:AddTab("Settings")
    SaveManager:BuildConfigSection(SettingsTab)

    local autoloadPath = SaveManager.Folder .. "/settings/autoload.txt"
    if typeof(writefile) == "function" and typeof(isfolder) == "function" then
        SaveManager:BuildFolderTree()
        if not isfile(autoloadPath) then
            writefile(autoloadPath, autoloadName)
        else
            local raw = readfile(autoloadPath)
            if type(raw) == "string" and raw:gsub("%s+", "") ~= "" then
                autoloadName = raw:gsub("%s+", "")
            end
        end
        local configPath = SaveManager.Folder .. "/settings/" .. autoloadName .. ".json"
        if isfile(configPath) then
            SaveManager:LoadAutoloadConfig()
        end
    end

    local bindNames = {
        "Aimbot",
        "AimVisibleOnly",
        "DrawFov",
        "Spin",
        "RecoilPull",
        "SilentAim",
        "SilentVisibleOnly",
        "Backtrack",
        "BacktrackAim",
        "Triggerbot",
        "TriggerbotVisibleOnly",
        "WalkSpeedBoost",
        "JumpBoost",
        "ForceThirdPerson",
        "SpeedHud",
        "Chams",
        "ChamThroughWalls",
        "WeaponCustomColor",
        "Crosshair",
        "Fullbright",
        "WorldEsp",
        "AuditEsp",
        "SkeletonEsp",
        "HeadDot",
        "TeamCheckVis",
        "OffScreen",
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
            "SilentAimFov",
            "BacktrackMs",
            "TriggerbotDelay",
            "TriggerbotFov",
            "TriggerbotMaxDistance",
            "TriggerbotActivation",
            "WalkSpeed",
            "JumpPower",
            "ThirdPersonDistance",
            "ShoulderHeight",
            "ChamMaterial",
            "ChamFill",
            "WeaponTransparency",
            "WeaponColorR",
            "WeaponColorG",
            "WeaponColorB",
            "CrosshairSize",
            "CrosshairGap",
            "WeaponMaterial",
        }) do
            if O[name] then
                O[name]:OnChanged(syncAll)
            end
        end
    end
    task.defer(syncAll)

    return { library = Library, window = Window }
end

return UI