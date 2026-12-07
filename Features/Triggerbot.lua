local TargetSelect = nil

local Triggerbot = {}
Triggerbot.__index = Triggerbot

local MIN_AUTO_GAP = 0.055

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

function Triggerbot:_virtual()
    return self.app.virtualInput
end

function Triggerbot:_delay()
    local cfg = self:_cfg()
    local ms = math.clamp(cfg and cfg.triggerbotDelayMs or 100, 0, 2000)
    return ms / 1000
end

function Triggerbot:_maxDistance()
    local cfg = self:_cfg()
    return math.clamp(cfg and cfg.triggerbotMaxDistance or 650, 40, 2500)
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

function Triggerbot:_centerScreenDir(cam)
    local vs = cam.ViewportSize
    local ray = cam:ViewportPointToRay(vs.X * 0.5, vs.Y * 0.5)
    if not ray then
        return cam.CFrame.LookVector
    end
    return ray.Direction.Unit
end

function Triggerbot:_rayIgnore(cam, lp)
    local ignore = { lp.Character, cam }
    if cam then
        for _, child in ipairs(cam:GetChildren()) do
            ignore[#ignore + 1] = child
        end
    end
    return ignore
end

function Triggerbot:_playerFromInstance(inst)
    if not inst then
        return nil
    end
    local model = inst:FindFirstAncestorOfClass("Model")
    if not model or not model:FindFirstChildOfClass("Humanoid") then
        return nil
    end
    return self.app.services.Players:GetPlayerFromCharacter(model)
end

function Triggerbot:_centerScreenHit()
    local lp = self.app.localPlayer
    local cam = workspace.CurrentCamera
    if not cam or not lp or not lp.Character then
        return false
    end
    local ts = TargetSelect or self.app.targetSelect
    if not ts then
        return false
    end
    local origin = cam.CFrame.Position
    local dir = self:_centerScreenDir(cam)
    local maxDist = self:_maxDistance()
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = self:_rayIgnore(cam, lp)
    params.IgnoreWater = true
    local hit = workspace:Raycast(origin, dir * maxDist, params)
    if not hit or not hit.Instance then
        return false
    end
    local plr = self:_playerFromInstance(hit.Instance)
    if not plr or plr == lp or not self.app.team:isEnemy(plr) then
        return false
    end
    local char = plr.Character
    if not char or not ts.isLiving or not ts.isLiving(char) then
        return false
    end
    local cfg = self:_cfg()
    if cfg and cfg.triggerbotVisibleOnly == true then
        local vis = self.app.visibility
        local aimPart = hit.Instance
        if vis and vis.canSeePartFromCamera and aimPart:IsA("BasePart") then
            if not vis.canSeePartFromCamera(lp.Character, char, aimPart) then
                return false
            end
        elseif vis and vis.canSeeCharacter then
            if not vis.canSeeCharacter(lp.Character, char) then
                return false
            end
        end
    end
    local aimPos = hit.Position
    if hit.Instance:IsA("BasePart") then
        aimPos = hit.Instance.Position
    end
    return true, aimPos
end

function Triggerbot:_userHoldingFire()
    local UIS = self.app.services.UserInputService
    return UIS and UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
end

function Triggerbot:_ensureWeaponReady(profile)
    if not profile then
        return false
    end
    if profile.ensureWeaponHooks then
        profile.ensureWeaponHooks()
    end
    if profile.getWeaponState then
        local ws = profile.getWeaponState()
        if ws then
            return true
        end
        if profile._nextWeaponGcScan ~= nil then
            profile._nextWeaponGcScan = 0
            ws = profile.getWeaponState()
            if ws then
                return true
            end
        end
        return false
    end
    return true
end

function Triggerbot:_fireOnce(aimPos)
    local profile = self.app.placeProfile
    if not self:_ensureWeaponReady(profile) then
        return false
    end

    local opts = {}
    local cfg = self:_cfg()
    local silent = self.app.silentAim
    if silent and cfg and cfg.silentAim and silent.pickTarget then
        local _, pos = silent:pickTarget()
        if typeof(pos) == "Vector3" then
            opts.aimPos = pos
        end
    end
    if not opts.aimPos and typeof(aimPos) == "Vector3" then
        opts.aimPos = aimPos
    end

    if profile.emitClientFire and profile.emitClientFire(opts) then
        return true
    end
    if profile.invokePredictShot and profile.invokePredictShot() then
        return true
    end

    local vi = self:_virtual()
    if vi and vi.click then
        task.spawn(vi.click)
        return true
    end
    return false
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

    local onTarget, aimPos = self:_centerScreenHit()
    if not onTarget then
        return
    end
    if self:_userHoldingFire() then
        return
    end

    local throttle = self:_delay()
    if throttle <= 0 then
        throttle = MIN_AUTO_GAP
    end
    local now = os.clock()
    if now - self._lastShot < throttle then
        return
    end
    if not self:_fireOnce(aimPos) then
        return
    end
    self._lastShot = now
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
    pcall(function()
        local cr = self.app.combatRemotes
        if cr and cr.sync then
            cr.sync()
        end
    end)
    self._lastShot = 0
    self._hb = self.app.services.RunService.Heartbeat:Connect(function()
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