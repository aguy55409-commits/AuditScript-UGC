local UI = {}

local ICONS = {
    aim = "rbxassetid://8547249956",
    move = "rbxassetid://8547310764",
    visual = "rbxassetid://8547254518",
    config = "rbxassetid://8547269749",
}

local function loadLibrary()
    local g = getgenv()
    if g.AUDIT_PUPPYWARE_LIB then
        return g.AUDIT_PUPPYWARE_LIB
    end
    local read = readfile or (syn and syn.readfile)
    local loader = loadstring or load
    local root = g.AUDIT_ROOT or "AuditScript"
    if read and loader then
        local ok, lib = pcall(function()
            local src = read(root .. "/UI/PuppyWareLib.lua")
            local chunk = loader(src, root .. "/UI/PuppyWareLib.lua")
            return chunk()
        end)
        if ok and type(lib) == "table" then
            g.AUDIT_PUPPYWARE_LIB = lib
            return lib
        end
    end
    error("[Audit] PuppyWareLib load failed")
end

local function ensureConfigFolder()
    if typeof(isfolder) ~= "function" or typeof(makefolder) ~= "function" then
        return nil
    end
    local base = "PuppyWare/Configs"
    if not isfolder("PuppyWare") then
        pcall(makefolder, "PuppyWare")
    end
    if not isfolder(base) then
        pcall(makefolder, base)
    end
    return base .. "/audit_main.json"
end

function UI.build(ctx)
    local state = ctx.state
    local applyFeatures = ctx.applyFeatures
    local onUnload = ctx.onUnload
    local cfg = state.config

    local library = loadLibrary()
    local W = {}
    local saveScheduled = false

    local function persistConfig()
        if typeof(writefile) ~= "function" then
            return
        end
        local path = ensureConfigFolder()
        if not path then
            return
        end
        local Http = game:GetService("HttpService")
        pcall(function()
            writefile(path, Http:JSONEncode(cfg))
        end)
    end

    local function schedulePersist()
        if saveScheduled then
            return
        end
        saveScheduled = true
        task.delay(0.35, function()
            saveScheduled = false
            persistConfig()
        end)
    end

    local function syncAll()
        if applyFeatures then
            applyFeatures()
        end
        schedulePersist()
    end

    local function bindToggle(section, keyPath, name, getDefault, setVal)
        local parts = string.split(keyPath, ".")
        local ref = cfg
        for i = 1, #parts - 1 do
            ref = ref[parts[i]]
        end
        local leaf = parts[#parts]
        local widget = section:CreateToggle({
            Name = name,
            State = ref[leaf] ~= nil and ref[leaf] or getDefault(),
            callback = function(v)
                ref[leaf] = v
                syncAll()
            end,
        })
        W[keyPath] = widget
        return widget
    end

    local function bindSlider(section, keyPath, name, min, max, decimals, suffix, scale)
        scale = scale or 1
        local parts = string.split(keyPath, ".")
        local ref = cfg
        for i = 1, #parts - 1 do
            ref = ref[parts[i]]
        end
        local leaf = parts[#parts]
        local widget = section:CreateSlider({
            Name = name,
            Min = min,
            Max = max,
            Decimals = decimals or 1,
            Suffix = suffix or "",
            State = (ref[leaf] ~= nil and ref[leaf] or 0) * scale,
            callback = function(v)
                ref[leaf] = v / scale
                syncAll()
            end,
        })
        W[keyPath] = widget
    end

    local function bindDropdown(section, keyPath, name, options, indexFromValue, valueFromIndex)
        local parts = string.split(keyPath, ".")
        local ref = cfg
        for i = 1, #parts - 1 do
            ref = ref[parts[i]]
        end
        local leaf = parts[#parts]
        local current = ref[leaf]
        local idx = indexFromValue(current) or 1
        local widget = section:CreateDropdown({
            Name = name,
            Options = options,
            State = idx,
            callback = function(i)
                ref[leaf] = valueFromIndex(i)
                syncAll()
            end,
        })
        W[keyPath] = widget
    end

    local path = ensureConfigFolder()
    if path and typeof(readfile) == "function" and typeof(isfile) == "function" and isfile(path) then
        pcall(function()
            local Http = game:GetService("HttpService")
            local decoded = Http:JSONDecode(readfile(path))
            if type(decoded) == "table" then
                for k, v in pairs(decoded) do
                    if type(cfg[k]) == "table" and type(v) == "table" then
                        for k2, v2 in pairs(v) do
                            cfg[k][k2] = v2
                        end
                    else
                        cfg[k] = v
                    end
                end
            end
        end)
    end

    local window = library:CreateWindow({})
    window.Accent = Color3.fromRGB(255, 120, 30)
    window._beforeUnload = onUnload

    local aimPage = window:CreatePage({ Icon = ICONS.aim })
    local movePage = window:CreatePage({ Icon = ICONS.move })
    local visPage = window:CreatePage({ Icon = ICONS.visual })
    local cfgPage = window:CreatePage({ Icon = ICONS.config })

    local aimL = aimPage:CreateSection({ Name = "Aimbot", Size = 280, Side = "Left" })
    bindToggle(aimL, "aim.aimbot", "Aimbot", function()
        return false
    end)
    bindSlider(aimL, "aim.aimbotFov", "Aimbot FOV", 15, 360, 1, "°", 1)
    bindToggle(aimL, "aim.drawFov", "Draw FOV circles", function()
        return false
    end)
    bindSlider(aimL, "aim.aimbotSmooth", "Smooth", 1, 50, 1, "", 1)
    bindToggle(aimL, "aim.aimVisibleOnly", "Visible only", function()
        return false
    end)
    bindDropdown(aimL, "aim.aimPart", "Target part", { "Head", "Torso", "HumanoidRootPart" }, function(v)
        for i, o in ipairs({ "Head", "Torso", "HumanoidRootPart" }) do
            if o == v then
                return i
            end
        end
        return 1
    end, function(i)
        return ({ "Head", "Torso", "HumanoidRootPart" })[i]
    end)

    local silentS = aimPage:CreateSection({ Name = "Silent aim", Size = 140, Side = "Left" })
    bindToggle(silentS, "aim.silentAim", "Silent aim (server aimDir)", function()
        return false
    end)
    bindSlider(silentS, "aim.silentAimFov", "Silent FOV", 15, 360, 1, "°", 1)
    bindToggle(silentS, "aim.silentVisibleOnly", "Silent visible only", function()
        return false
    end)

    local combatS = aimPage:CreateSection({ Name = "Combat", Size = 220, Side = "Right" })
    bindToggle(combatS, "aim.noSpread", "No spread", function()
        return false
    end)
    bindToggle(combatS, "aim.wallbang", "Shoot through walls", function()
        return false
    end)
    bindToggle(combatS, "aim.recoilPull", "Recoil pull", function()
        return false
    end)
    bindSlider(combatS, "aim.recoilPullStrength", "Pull strength", 20, 100, 1, "%", 100)
    bindSlider(combatS, "aim.recoilPullSpeed", "Pull speed", 6, 60, 1, "", 1)
    bindToggle(combatS, "aim.rapidFire", "Rapid fire", function()
        return false
    end)
    bindSlider(combatS, "aim.rapidFireRate", "Shots per second", 6, 45, 1, "", 1)
    bindToggle(combatS, "aim.rapidFireMacro", "Extra predict while firing", function()
        return true
    end)
    bindToggle(combatS, "aim.spin", "Spin", function()
        return false
    end)
    bindSlider(combatS, "aim.spinSpeed", "Spin speed", 4, 48, 1, "", 1)

    local moveL = movePage:CreateSection({ Name = "Movement", Size = 220, Side = "Left" })
    bindToggle(moveL, "movement.speedHud", "Speed readout", function()
        return false
    end)
    bindToggle(moveL, "movement.walkSpeedBoost", "WalkSpeed override", function()
        return false
    end)
    bindSlider(moveL, "movement.walkSpeed", "Walk speed", 8, 80, 1, "", 1)
    bindToggle(moveL, "movement.jumpBoost", "JumpPower override", function()
        return false
    end)
    bindSlider(moveL, "movement.jumpPower", "Jump power", 20, 120, 1, "", 1)

    local moveR = movePage:CreateSection({ Name = "Camera", Size = 160, Side = "Right" })
    bindToggle(moveR, "camera.forceThirdPerson", "Third person", function()
        return false
    end)
    bindSlider(moveR, "camera.thirdPersonDistance", "Camera distance", 4, 24, 1, "", 1)
    bindSlider(moveR, "camera.shoulderHeight", "Shoulder height", 50, 250, 1, "%", 100)

    local matList = (state.materialPresets and state.materialPresets.ALL)
        or { "Default", "Highlight", "Neon", "Glass", "ForceField", "Metal" }

    local espS = visPage:CreateSection({ Name = "ESP", Size = 280, Side = "Left" })
    bindToggle(espS, "visual.espEnabled", "ESP", function()
        return false
    end)
    bindToggle(espS, "visual.skeleton", "Skeleton", function()
        return true
    end)
    bindToggle(espS, "visual.headDot", "Head dot", function()
        return true
    end)
    bindToggle(espS, "team.enabled", "Team check", function()
        return true
    end)
    bindToggle(espS, "visual.offScreen", "Off-screen indicators", function()
        return false
    end)
    bindToggle(espS, "visual.crosshair", "Custom crosshair", function()
        return false
    end)
    bindSlider(espS, "visual.crosshairSize", "Crosshair size", 2, 24, 1, "", 1)
    bindSlider(espS, "visual.crosshairGap", "Crosshair gap", 0, 20, 1, "", 1)
    bindToggle(espS, "visual.fullbright", "Fullbright", function()
        return false
    end)
    bindToggle(espS, "visual.worldEsp", "World ESP", function()
        return false
    end)

    local chamS = visPage:CreateSection({ Name = "Chams", Size = 180, Side = "Right" })
    bindToggle(chamS, "visual.chams", "Chams", function()
        return false
    end)
    bindDropdown(chamS, "visual.chamMaterial", "Material", matList, function(v)
        for i, o in ipairs(matList) do
            if o == v then
                return i
            end
        end
        return 1
    end, function(i)
        return matList[i]
    end)
    bindSlider(chamS, "visual.chamFill", "Fill / opacity", 0, 95, 1, "%", 100)
    bindToggle(chamS, "visual.chamThroughWalls", "Through walls", function()
        return true
    end)

    local wpnMats = {}
    for _, name in ipairs(matList) do
        if name ~= "Highlight" then
            table.insert(wpnMats, name)
        end
    end
    local vmS = visPage:CreateSection({ Name = "Viewmodel", Size = 260, Side = "Right" })
    bindToggle(vmS, "weapon.enabled", "Weapon style", function()
        return false
    end)
    bindDropdown(vmS, "weapon.material", "Material", wpnMats, function(v)
        for i, o in ipairs(wpnMats) do
            if o == v then
                return i
            end
        end
        return 1
    end, function(i)
        return wpnMats[i]
    end)
    bindSlider(vmS, "weapon.transparency", "Transparency", 0, 100, 1, "%", 100)
    bindToggle(vmS, "weapon.useCustomColor", "Custom color", function()
        return false
    end)
    bindSlider(vmS, "weapon.colorR", "Color R", 0, 255, 1, "", 1)
    bindSlider(vmS, "weapon.colorG", "Color G", 0, 255, 1, "", 1)
    bindSlider(vmS, "weapon.colorB", "Color B", 0, 255, 1, "", 1)

    local cfgS = cfgPage:CreateSection({ Name = "Script", Size = 120, Side = "Left" })
    cfgS:CreateButton({
        Name = "Unload (or press X)",
        callback = function()
            window:Unload()
        end,
    })

    task.defer(syncAll)

    return { library = library, window = window, widgets = W }
end

return UI