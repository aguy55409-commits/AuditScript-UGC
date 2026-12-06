local TargetSelect = nil

local Triggerbot = {}
Triggerbot.__index = Triggerbot

local RAY_LEN = 2048

local ACTIVATION_KEYS = {
    Always = true,
    Mouse2 = "MouseButton2",
    LeftShift = Enum.KeyCode.LeftShift,
    LeftAlt = Enum.KeyCode.LeftAlt,
    E = Enum.KeyCode.E,
}

function Triggerbot.new(app)
    return setmetatable({
        app = app,
        _hb = nil,
        _lastShot = 0,
    }, Triggerbot)
end

function Triggerbot:_cfg()
    return self.app.config and self.app.config.aim
end

function Triggerbot:_enabled()
    local cfg = self:_cfg()
    return cfg and cfg.triggerbot == true
end

function Triggerbot:_delay()
    local cfg = self:_cfg()
    local ms = math.clamp(cfg and cfg.triggerbotDelayMs or 0, 0, 600)
    return ms / 1000
end

function Triggerbot:_activationOk()
    local cfg = self:_cfg()
    local mode = (cfg and cfg.triggerbotActivation) or "Always"
    if mode == "Always" or mode == "" then
        return true
    end
    local UIS = self.app.services.UserInputService
    if not UIS then
        return false
    end
    local spec = ACTIVATION_KEYS[mode]
    if spec == "MouseButton2" then
        return UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    end
    if typeof(spec) == "EnumItem" then
        return UIS:IsKeyDown(spec)
    end
    return true
end

function Triggerbot:_playerFromInstance(inst)
    if not inst then
        return nil
    end
    local model = inst:FindFirstAncestorOfClass("Model")
    if not model then
        return nil
    end
    return self.app.services.Players:GetPlayerFromCharacter(model)
end

function Triggerbot:_crosshairHit()
    local lp = self.app.localPlayer
    local cam = workspace.CurrentCamera
    if not cam or not lp or not lp.Character then
        return nil, nil
    end
    local ts = TargetSelect or self.app.targetSelect
    if not ts then
        return nil, nil
    end

    local origin = cam.CFrame.Position
    local dir = cam.CFrame.LookVector
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignore = { lp.Character, cam }
    for _, child in ipairs(cam:GetChildren()) do
        ignore[#ignore + 1] = child
    end
    params.FilterDescendantsInstances = ignore
    params.IgnoreWater = true

    local hit = workspace:Raycast(origin, dir * RAY_LEN, params)
    if not hit or not hit.Instance then
        return nil, nil
    end

    local plr = self:_playerFromInstance(hit.Instance)
    if not plr or plr == lp or not self.app.team:isEnemy(plr) then
        return nil, nil
    end
    local char = plr.Character
    if not char or not ts.isLiving or not ts.isLiving(char) then
        return nil, nil
    end

    local cfg = self:_cfg()
    if cfg and cfg.triggerbotVisibleOnly == true then
        local vis = self.app.visibility
        local aimPart = hit.Instance
        if vis and vis.canSeePartFromCamera and aimPart:IsA("BasePart") then
            if not vis.canSeePartFromCamera(lp.Character, char, aimPart) then
                return nil, nil
            end
        elseif vis and vis.canSeeCharacter then
            if not vis.canSeeCharacter(lp.Character, char) then
                return nil, nil
            end
        end
    end

    local aimPos = hit.Position
    if hit.Instance:IsA("BasePart") then
        aimPos = hit.Instance.Position
    end
    return plr, aimPos
end

function Triggerbot:_shootAt(worldPos)
    local profile = self.app.placeProfile
    if not profile then
        return
    end
    if profile.ensureWeaponHooks then
        profile.ensureWeaponHooks()
    end
    local ws = profile.getWeaponState and profile.getWeaponState() or profile._lastWeaponState
    local fr = self.app.fireRateHook
    if ws and fr and fr.zeroWeaponFireTimers then
        fr.zeroWeaponFireTimers(ws)
    end
    if profile.emitClientFire then
        profile.emitClientFire({ aimPos = worldPos })
        return
    end
    if typeof(worldPos) == "Vector3" and profile.fireAt and profile.fireAt(worldPos) then
        return
    end
    if profile.invokePredictShot then
        profile.invokePredictShot()
    end
end

function Triggerbot:_tick()
    if not self:_enabled() then
        return
    end
    if not self:_activationOk() then
        return
    end
    local UIS = self.app.services.UserInputService
    if UIS and UIS:GetFocusedTextBox() then
        return
    end

    local _plr, aimPos = self:_crosshairHit()
    if not aimPos then
        return
    end

    local throttle = self:_delay()
    if throttle > 0 then
        local now = os.clock()
        if now - self._lastShot < throttle then
            return
        end
        self._lastShot = now
    end
    self:_shootAt(aimPos)
end

function Triggerbot:start()
    self:stop()
    if not self:_enabled() then
        return
    end
    TargetSelect = self.app.targetSelect
    local profile = self.app.placeProfile
    if profile and profile.ensureWeaponHooks then
        profile.ensureWeaponHooks()
    end
    if profile and profile.syncNetEventHook then
        pcall(profile.syncNetEventHook)
    end
    self._lastShot = 0
    local rs = self.app.services.RunService
    self._hb = rs.RenderStepped:Connect(function()
        self:_tick()
    end)
end

function Triggerbot:stop()
    if self._hb then
        self._hb:Disconnect()
        self._hb = nil
    end
end

return Triggerbot