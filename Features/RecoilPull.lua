local RECOIL_STEP = "AuditRecoilPull"

local RecoilPull = {}
RecoilPull.__index = RecoilPull

local function pitchYawFromLook(look)
    if typeof(look) ~= "Vector3" or look.Magnitude < 1e-6 then
        return 0, 0
    end
    look = look.Unit
    local pitch = math.asin(math.clamp(look.Y, -1, 1))
    local yaw = math.atan2(-look.X, -look.Z)
    return pitch, yaw
end

local function wrapAngle(a)
    while a > math.pi do
        a -= math.pi * 2
    end
    while a < -math.pi do
        a += math.pi * 2
    end
    return a
end

function RecoilPull.new(app)
    return setmetatable({
        app = app,
        _predictConn = nil,
        _shotConn = nil,
        _renderBound = false,
        _preCf = nil,
        _kickFrames = 0,
        _kickPitch = 0,
        _kickYaw = 0,
        _pullPitch = 0,
        _pullYaw = 0,
    }, RecoilPull)
end

function RecoilPull:_capturePreShot()
    local cam = workspace.CurrentCamera
    if not cam then
        return
    end
    self._preCf = cam.CFrame
    self._kickFrames = 3
    self._kickPitch = 0
    self._kickYaw = 0
end

function RecoilPull:_sampleKick()
    local cfg = self.app.config.aim
    if not cfg or not cfg.recoilPull then
        return
    end
    if not self._preCf or self._kickFrames <= 0 then
        return
    end
    local cam = workspace.CurrentCamera
    if not cam then
        return
    end

    local preP, preY = pitchYawFromLook(self._preCf.LookVector)
    local curP, curY = pitchYawFromLook(cam.CFrame.LookVector)
    local dPitch = curP - preP
    local dYaw = wrapAngle(curY - preY)

    if math.abs(dPitch) > math.abs(self._kickPitch) then
        self._kickPitch = dPitch
    end
    if math.abs(dYaw) > math.abs(self._kickYaw) then
        self._kickYaw = dYaw
    end

    self._kickFrames -= 1
    if self._kickFrames <= 0 then
        local strength = math.clamp(cfg.recoilPullStrength or 0.82, 0, 1)
        local pitchKick = self._kickPitch
        if pitchKick > 0.00015 then
            self._pullPitch += -pitchKick * strength
        end
        local yawKick = self._kickYaw
        if math.abs(yawKick) > 0.00015 then
            self._pullYaw += -yawKick * strength * 0.4
        end
        self._preCf = nil
    end
end

function RecoilPull:_applyPull(dt)
    local cfg = self.app.config.aim
    if not cfg or not cfg.recoilPull then
        self._pullPitch = 0
        self._pullYaw = 0
        return
    end
    local cam = workspace.CurrentCamera
    if not cam then
        return
    end
    if cam.CameraType == Enum.CameraType.Watch then
        return
    end

    self:_sampleKick()

    local speed = math.clamp(cfg.recoilPullSpeed or 22, 4, 80)
    local alpha = math.clamp(dt * speed, 0, 1)
    local dP = self._pullPitch * alpha
    local dY = self._pullYaw * alpha
    if math.abs(dP) < 1e-7 and math.abs(dY) < 1e-7 then
        return
    end
    self._pullPitch -= dP
    self._pullYaw -= dY
    cam.CFrame = cam.CFrame * CFrame.Angles(dP, dY, 0)
end

function RecoilPull:_bindRender()
    if self._renderBound then
        return
    end
    self._renderBound = true
    local rs = self.app.services.RunService
    rs:BindToRenderStep(RECOIL_STEP, Enum.RenderPriority.Camera.Value + 3, function(dt)
        self:_applyPull(dt)
    end)
end

function RecoilPull:_unbindRender()
    if not self._renderBound then
        return
    end
    self._renderBound = false
    pcall(function()
        self.app.services.RunService:UnbindFromRenderStep(RECOIL_STEP)
    end)
end

function RecoilPull:start()
    self:stop()
    local profile = self.app.placeProfile
    if not profile then
        return
    end
    profile.ensureWeaponHooks()
    self._predictConn = profile.addPredictModifier(function()
        self:_capturePreShot()
    end)
    self._shotConn = profile.onShotFired(function()
        if not self._preCf then
            self:_capturePreShot()
        end
    end)
    self:_bindRender()
end

function RecoilPull:stop()
    self._preCf = nil
    self._kickFrames = 0
    self._pullPitch = 0
    self._pullYaw = 0
    if self._predictConn then
        pcall(function()
            self._predictConn:Disconnect()
        end)
        self._predictConn = nil
    end
    if self._shotConn then
        pcall(function()
            self._shotConn:Disconnect()
        end)
        self._shotConn = nil
    end
    self:_unbindRender()
end

return RecoilPull