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

    pcall(function()
        local root = getgenv().AUDIT_ROOT or "AuditScript"
        local rf = readfile
        if rf then
            local src = rf(root .. "/UI/UITheme.lua")
            if src and src ~= "" then
                local UITheme = loadstring(src)()
                if UITheme and UITheme.apply then
                    UITheme.apply(Library)
                end
            end
        end
    end)

    local Window = Library:CreateWindow({
        Title = "Audit · " .. tostring(getgenv().AUDIT_VERSION or "dev"),
        Center = true,
        AutoShow = true,
        TabPadding = 10,
        MenuFadeTime = 0.15,
    })

    local Tabs = {
        Combat = Window:AddTab("Combat"),
        Aim = Window:AddTab("Aim"),
        Visuals = Window:AddTab("Visuals"),
        Player = Window:AddTab("Player"),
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

    local SilentBox = Tabs.Combat:AddLeftGroupbox("Silent aim")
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

    local AssistBox = Tabs.Combat:AddLeftGroupbox("Combat assist")
    AssistBox:AddToggle("AutoShoot", {
        Text = "Auto shoot (FOV target)",
        Default = state.config.aim.autoShoot == true,
    })
    AssistBox:AddSlider("AutoShootFov", {
        Text = "Auto shoot FOV",
        Default = state.config.aim.autoShootFov or 90,
        Min = 10,
        Max = 180,
        Rounding = 0,
        Suffix = "°",
    })
    AssistBox:AddToggle("AutoReload", {
        Text = "Auto reload (empty mag)",
        Default = state.config.aim.autoReload == true,
    })
    AssistBox:AddToggle("PredictionLead", {
        Text = "Movement prediction",
        Default = state.config.aim.predictionLead ~= false,
    })
    AssistBox:AddSlider("PredictionMs", {
        Text = "Prediction (ms)",
        Default = state.config.aim.predictionMs or 85,
        Min = 0,
        Max = 250,
        Rounding = 0,
    })
    AssistBox:AddDropdown("TargetPriority", {
        Text = "Target priority",
        Default = state.config.aim.targetPriority or "fov",
        Values = { "fov", "distance", "health" },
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

    local MoveBox = Tabs.Player:AddLeftGroupbox("Movement")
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

    local CamBox = Tabs.Player:AddRightGroupbox("Camera")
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

    local BacktrackBox = Tabs.Combat:AddRightGroupbox("Backtrack")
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

    local TriggerBox = Tabs.Combat:AddRightGroupbox("Triggerbot")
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

    local PlayerMisc = Tabs.Player:AddLeftGroupbox("Extras")
    PlayerMisc:AddToggle("FovEnabled", {
        Text = "Custom FOV",
        Default = state.config.camera and state.config.camera.fovEnabled,
    })
    PlayerMisc:AddSlider("FovValue", {
        Text = "FOV",
        Default = (state.config.camera and state.config.camera.fov) or 70,
        Min = 40,
        Max = 120,
        Rounding = 0,
    })
    PlayerMisc:AddToggle("AntiAfk", {
        Text = "Anti-AFK",
        Default = state.config.player and state.config.player.antiAfk,
    })
    PlayerMisc:AddToggle("Watermark", {
        Text = "Watermark",
        Default = state.config.ui and state.config.ui.watermark ~= false,
    })

    local EspBox = Tabs.Visuals:AddLeftGroupbox("Players")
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
        Text = "Off-screen arrows",
        Default = state.config.visual.offScreen,
    })
    EspBox:AddSlider("EspMaxDistance", {
        Text = "ESP max distance",
        Default = state.config.visual.maxDistance or 400,
        Min = 80,
        Max = 2500,
        Rounding = 0,
    })

    local WorldBox = Tabs.Visuals:AddLeftGroupbox("World & HUD")
    WorldBox:AddToggle("Fullbright", {
        Text = "Fullbright",
        Default = state.config.visual.fullbright,
    })
    WorldBox:AddToggle("WorldEsp", {
        Text = "World ESP",
        Default = state.config.visual.worldEsp,
    })
    WorldBox:AddToggle("Crosshair", {
        Text = "Custom crosshair",
        Default = state.config.visual.crosshair,
    })
    WorldBox:AddSlider("CrosshairSize", {
        Text = "Crosshair size",
        Default = state.config.visual.crosshairSize or 6,
        Min = 2,
        Max = 24,
        Rounding = 0,
    })
    WorldBox:AddSlider("CrosshairGap", {
        Text = "Crosshair gap",
        Default = state.config.visual.crosshairGap or 4,
        Min = 0,
        Max = 20,
        Rounding = 0,
    })

    local matList = (state.materialPresets and state.materialPresets.ALL)
        or { "Default", "Highlight", "Neon", "Glass", "ForceField", "Metal" }

    local ChamBox = Tabs.Visuals:AddRightGroupbox("Chams")
    ChamBox:AddToggle("Chams", {
        Text = "Chams",
        Default = state.config.visual.chams,
    })
    ChamBox:AddDropdown("ChamMode", {
        Text = "Style",
        Default = state.config.visual.chamMode or "Smooth",
        Values = { "Smooth", "Outline", "Material" },
    })
    ChamBox:AddDropdown("ChamMaterial", {
        Text = "Material (Material mode)",
        Default = state.config.visual.chamMaterial or "ForceField",
        Values = matList,
    })
    ChamBox:AddSlider("ChamFill", {
        Text = "Fill",
        Default = (state.config.visual.chamFill or 0.42) * 100,
        Min = 0,
        Max = 90,
        Rounding = 0,
        Suffix = "%",
    })
    ChamBox:AddSlider("ChamOutline", {
        Text = "Outline",
        Default = (state.config.visual.chamOutline or 0.15) * 100,
        Min = 0,
        Max = 100,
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
            aim.autoShoot = toggleVal("AutoShoot", aim.autoShoot)
            aim.autoShootFov = optVal("AutoShootFov", aim.autoShootFov or 90)
            aim.autoReload = toggleVal("AutoReload", aim.autoReload)
            aim.predictionLead = toggleVal("PredictionLead", aim.predictionLead ~= false)
            aim.predictionMs = optVal("PredictionMs", aim.predictionMs or 85)
            local pri = optVal("TargetPriority", aim.targetPriority or "fov")
            if type(pri) == "string" then
                aim.targetPriority = pri
            end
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
        local chamMode = optVal("ChamMode", c.visual.chamMode or "Smooth")
        if type(chamMode) == "string" then
            c.visual.chamMode = chamMode
        end
        c.visual.chamMaterial = optVal("ChamMaterial", c.visual.chamMaterial or "ForceField")
        c.visual.chamFill = (optVal("ChamFill", (c.visual.chamFill or 0.42) * 100) or 42) / 100
        c.visual.chamOutline = (optVal("ChamOutline", (c.visual.chamOutline or 0.15) * 100) or 15) / 100
        c.visual.chamThroughWalls = toggleVal("ChamThroughWalls", c.visual.chamThroughWalls)
        c.visual.maxDistance = optVal("EspMaxDistance", c.visual.maxDistance or 400)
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
        c.camera.fovEnabled = toggleVal("FovEnabled", c.camera.fovEnabled)
        c.camera.fov = optVal("FovValue", c.camera.fov or 70)
        if not c.ui then
            c.ui = { watermark = true }
        end
        if not c.player then
            c.player = { antiAfk = false }
        end
        c.ui.watermark = toggleVal("Watermark", c.ui.watermark ~= false)
        c.player.antiAfk = toggleVal("AntiAfk", c.player.antiAfk == true)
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
    local ScriptBox = SettingsTab:AddRightGroupbox("Script")
    ScriptBox:AddButton({
        Text = "Unload audit",
        Func = function()
            pcall(function()
                Library:Unload()
            end)
            if onUnload then
                onUnload()
            end
        end,
    })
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
        "AutoShoot",
        "AutoReload",
        "PredictionLead",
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
        "FovEnabled",
        "AntiAfk",
        "Watermark",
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
            "AutoShootFov",
            "PredictionMs",
            "TargetPriority",
            "TriggerbotDelay",
            "TriggerbotFov",
            "TriggerbotMaxDistance",
            "TriggerbotActivation",
            "WalkSpeed",
            "JumpPower",
            "ThirdPersonDistance",
            "ShoulderHeight",
            "ChamMode",
            "ChamMaterial",
            "ChamFill",
            "ChamOutline",
            "EspMaxDistance",
            "FovValue",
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