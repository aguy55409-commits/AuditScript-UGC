local TargetSelect = nil

local Triggerbot = {}
Triggerbot.__index = Triggerbot

local MIN_AUTO_GAP = 0.045
local CENTER_FOV_DEG = 8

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
        _enemyParts = {},
        _enemyPartsAt = 0,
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

function Triggerbot:_refreshEnemyParts()
    local now = os.clock()
    if now - self._enemyPartsAt < 0.35 and #self._enemyParts > 0 then
        return self._enemyParts
    end
    self._enemyPartsAt = now
    local list = {}
    local lp = self.app.localPlayer
    local ts = TargetSelect or self.app.targetSelect
    for _, plr in ipairs(self.app.services.Players:GetPlayers()) do
        if plr ~= lp and self.app.team:isEnemy(plr) and plr.Character then
            if ts and ts.isLiving and not ts.isLiving(plr.Character) then
                continue
            end
            for _, d in ipairs(plr.Character:GetDescendants()) do
                if d:IsA("BasePart") and d.Transparency < 1 then
                    list[#list + 1] = d
                end
            end
        end
    end
    self._enemyParts = list
    return list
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

function Triggerbot:_visibleOk(lp, char, aimPart)
    local cfg = self:_cfg()
    if not cfg or cfg.triggerbotVisibleOnly ~= true then
        return true
    end
    local vis = self.app.visibility
    if vis and vis.canSeePartFromCamera and aimPart and aimPart:IsA("BasePart") then
        return vis.canSeePartFromCamera(lp.Character, char, aimPart)
    end
    if vis and vis.canSeeCharacter then
        return vis.canSeeCharacter(lp.Character, char)
    end
    return true
end

function Triggerbot:_raycastCrosshairEnemy()
    local lp = self.app.localPlayer
    local cam = workspace.CurrentCamera
    if not cam or not lp or not lp.Character then
        return false
    end
    local parts = self:_refreshEnemyParts()
    if #parts == 0 then
        return false
    end
    local origin = cam.CFrame.Position
    local dir = self:_centerScreenDir(cam)
    local maxDist = self:_maxDistance()
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Include
    params.FilterDescendantsInstances = parts
    params.IgnoreWater = true
    local hit = workspace:Raycast(origin, dir * maxDist, params)
    if not hit or not hit.Instance then
        return false
    end
    local plr = self:_playerFromInstance(hit.Instance)
    if not plr or plr == lp then
        return false
    end
    local char = plr.Character
    if not self:_visibleOk(lp, char, hit.Instance) then
        return false
    end
    local aimPos = hit.Instance:IsA("BasePart") and hit.Instance.Position or hit.Position
    return true, aimPos
end

function Triggerbot:_fovCrosshairEnemy()
    local ts = TargetSelect or self.app.targetSelect
    if not ts or not ts.pickBest then
        return false
    end
    local cfg = self:_cfg()
    local _, pos = ts.pickBest(self.app, {
        fovDeg = CENTER_FOV_DEG,
        maxDistance = self:_maxDistance(),
        visibleOnly = cfg and cfg.triggerbotVisibleOnly == true,
        useCameraRay = cfg and cfg.triggerbotVisibleOnly == true,
    })
    if typeof(pos) ~= "Vector3" then
        return false
    end
    return true, pos
end

function Triggerbot:_acquireTarget()
    local ok, pos = self:_raycastCrosshairEnemy()
    if ok then
        return true, pos
    end
    return self:_fovCrosshairEnemy()
end

function Triggerbot:_prepWeapon(profile)
    if not profile then
        return nil
    end
    if profile.ensureWeaponHooks then
        profile.ensureWeaponHooks()
    end
    local ws = profile.getWeaponState and profile.getWeaponState()
    if not ws and profile.refreshWeaponState then
        ws = profile.refreshWeaponState()
    end
    local fr = self.app.fireRateHook
    if ws and fr and fr.zeroWeaponFireTimers then
        fr.zeroWeaponFireTimers(ws)
    end
    return ws
end

function Triggerbot:_fireOnce(aimPos)
    local profile = self.app.placeProfile
    self:_prepWeapon(profile)

    local opts = {}
    if typeof(aimPos) == "Vector3" then
        opts.aimPos = aimPos
    end
    local cfg = self:_cfg()
    local silent = self.app.silentAim
    if silent and cfg and cfg.silentAim and silent.pickTarget then
        local _, pos = silent:pickTarget()
        if typeof(pos) == "Vector3" then
            opts.aimPos = pos
        end
    end

    if profile and profile.emitClientFire and profile.emitClientFire(opts) then
        return true
    end
    if profile and profile.invokePredictShot and profile.invokePredictShot() then
        return true
    end

    local vi = self:_virtual()
    if vi and vi.click then
        vi.click()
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

    local onTarget, aimPos = self:_acquireTarget()
    if not onTarget then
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
    local fr = self.app.fireRateHook
    if fr and fr.install then
        pcall(fr.install, {
            placeProfile = profile,
            hookUtil = self.app.hookUtil,
        })
    end
    pcall(function()
        local cr = self.app.combatRemotes
        if cr and cr.sync then
            cr.sync()
        end
    end)
    self._lastShot = 0
    self._enemyPartsAt = 0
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