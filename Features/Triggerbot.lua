local TargetSelect = nil

local Triggerbot = {}
Triggerbot.__index = Triggerbot

local DEFAULT_MAX_DIST = 650
local DEFAULT_FOV = 22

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
        _holding = false,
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

function Triggerbot:_maxDistance()
    local cfg = self:_cfg()
    return math.clamp(cfg and cfg.triggerbotMaxDistance or DEFAULT_MAX_DIST, 40, 2500)
end

function Triggerbot:_fovDeg()
    local cfg = self:_cfg()
    return math.clamp(cfg and cfg.triggerbotFovDeg or DEFAULT_FOV, 2, 45)
end

function Triggerbot:_rayOrigin(cam)
    cam = cam or workspace.CurrentCamera
    if not cam then
        return nil
    end
    local util = self.app.viewmodelUtil
    if util and util.muzzlePosition then
        local muzzle = util.muzzlePosition(cam)
        if typeof(muzzle) == "Vector3" then
            return muzzle
        end
    end
    return cam.CFrame.Position
end

function Triggerbot:_crosshairRayHit()
    local lp = self.app.localPlayer
    local cam = workspace.CurrentCamera
    if not cam or not lp or not lp.Character then
        return false
    end
    local ts = TargetSelect or self.app.targetSelect
    if not ts then
        return false
    end

    local origin = self:_rayOrigin(cam)
    if typeof(origin) ~= "Vector3" then
        return false
    end
    local dir = cam.CFrame.LookVector
    local maxDist = self:_maxDistance()
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignore = { lp.Character, cam }
    for _, child in ipairs(cam:GetChildren()) do
        ignore[#ignore + 1] = child
    end
    params.FilterDescendantsInstances = ignore
    params.IgnoreWater = true

    local hit = workspace:Raycast(origin, dir * maxDist, params)
    if not hit or not hit.Instance then
        return false
    end
    if hit.Distance > maxDist then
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

    return true
end

function Triggerbot:_fovOnTarget()
    local ts = TargetSelect or self.app.targetSelect
    if not ts or not ts.pickBest then
        return false
    end
    local cfg = self:_cfg()
    local visibleOnly = cfg and cfg.triggerbotVisibleOnly == true
    local _, pos = ts.pickBest(self.app, {
        fovDeg = self:_fovDeg(),
        maxDistance = self:_maxDistance(),
        visibleOnly = visibleOnly,
        useCameraRay = visibleOnly,
        aimPart = cfg and cfg.aimPart,
    })
    return typeof(pos) == "Vector3"
end

function Triggerbot:_onTarget()
    if self:_crosshairRayHit() then
        return true
    end
    return self:_fovOnTarget()
end

function Triggerbot:_userHoldingFire()
    local UIS = self.app.services.UserInputService
    return UIS and UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
end

function Triggerbot:_releaseSynthetic()
    if not self._holding then
        return
    end
    local vi = self:_virtual()
    if vi and vi.setMouseButton1 then
        vi.setMouseButton1(false)
    end
    self._holding = false
end

function Triggerbot:_tick()
    if not self:_enabled() then
        self:_releaseSynthetic()
        return
    end
    if not self:_activationOk() then
        self:_releaseSynthetic()
        return
    end
    local UIS = self.app.services.UserInputService
    if UIS and UIS:GetFocusedTextBox() then
        self:_releaseSynthetic()
        return
    end

    local vi = self:_virtual()
    if not vi then
        return
    end

    local bt = self.app.backtrack
    if bt and bt:enabled() and bt:crosshairOnGhost() then
        local throttle = self:_delay()
        local useHold = throttle <= 0
        if useHold then
            if not self:_userHoldingFire() then
                if not self._holding and vi.setMouseButton1 and vi.setMouseButton1(true) then
                    self._holding = true
                end
            else
                self:_releaseSynthetic()
            end
        else
            self:_releaseSynthetic()
            local now = os.clock()
            if now - self._lastShot >= throttle and not self:_userHoldingFire() then
                self._lastShot = now
                if vi.click then
                    vi.click()
                end
            end
        end
        return
    end

    local onTarget = self:_onTarget()
    local throttle = self:_delay()
    local useHold = throttle <= 0

    if useHold then
        if onTarget and not self:_userHoldingFire() then
            if not self._holding and vi.setMouseButton1 and vi.setMouseButton1(true) then
                self._holding = true
            end
        else
            self:_releaseSynthetic()
        end
        return
    end

    self:_releaseSynthetic()
    if not onTarget then
        return
    end
    local now = os.clock()
    if now - self._lastShot < throttle then
        return
    end
    if self:_userHoldingFire() then
        return
    end
    self._lastShot = now
    if vi.click then
        vi.click()
    end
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
    self._holding = false
    local rs = self.app.services.RunService
    self._hb = rs.RenderStepped:Connect(function()
        self:_tick()
    end)
end

function Triggerbot:stop()
    self:_releaseSynthetic()
    if self._hb then
        self._hb:Disconnect()
        self._hb = nil
    end
end

return Triggerbot