local AimCombat = {}
AimCombat.__index = AimCombat

function AimCombat.new(app)
    return setmetatable({
        app = app,
        _renderConn = nil,
        _tickConn = nil,
        _spinYaw = nil,
        _fovAim = nil,
        _fovRage = nil,
        _lastRageShot = 0,
    }, AimCombat)
end

function AimCombat:fovRadiusPx(fovDeg)
    local cam = workspace.CurrentCamera
    if not cam then
        return 0
    end
    local vf = math.rad(cam.FieldOfView)
    local af = math.rad(math.clamp(fovDeg or 90, 1, 360))
    if vf <= 0.001 then
        return 0
    end
    return (cam.ViewportSize.Y * 0.5) * math.tan(af * 0.5) / math.tan(vf * 0.5)
end

function AimCombat:_requireVisible()
    local cfg = self.app.config.aim
    if not cfg then
        return false
    end
    return cfg.aimVisibleOnly == true
end

function AimCombat:_pickTarget(fovDeg, visibleOnly)
    local ts = self.app.targetSelect
    if not ts or not ts.pickBest then
        return nil, nil
    end
    local cfg = self.app.config.aim
    return ts.pickBest(self.app, {
        fovDeg = fovDeg,
        visibleOnly = visibleOnly,
        aimPart = cfg and cfg.aimPart,
    })
end

function AimCombat:_ensureFovDraw()
    if not Drawing or not Drawing.new then
        return
    end
    if not self._fovAim then
        local c = Drawing.new("Circle")
        c.Thickness = 1.5
        c.Filled = false
        c.NumSides = 64
        c.Color = Color3.fromRGB(90, 200, 255)
        c.Visible = false
        self._fovAim = c
    end
end

function AimCombat:_hideFovDraw()
    if self._fovAim then
        self._fovAim.Visible = false
    end
end

function AimCombat:_ensureRageFovDraw()
    if not Drawing or not Drawing.new then
        return
    end
    if not self._fovRage then
        local c = Drawing.new("Circle")
        c.Thickness = 1.5
        c.Filled = false
        c.NumSides = 64
        c.Color = Color3.fromRGB(255, 90, 90)
        c.Visible = false
        self._fovRage = c
    end
end

function AimCombat:_hideRageFovDraw()
    if self._fovRage then
        self._fovRage.Visible = false
    end
end

function AimCombat:_drawFov()
    local cfg = self.app.config.aim
    local cam = workspace.CurrentCamera
    if not cfg or not cfg.drawFov or not cam then
        self:_hideFovDraw()
        self:_hideRageFovDraw()
        return
    end
    if cfg.ragebot then
        self:_hideFovDraw()
        self:_ensureRageFovDraw()
        if self._fovRage then
            self._fovRage.Position = cam.ViewportSize * 0.5
            self._fovRage.Radius = self:fovRadiusPx(cfg.ragebotFov or 110)
            self._fovRage.Visible = self._fovRage.Radius > 2
        end
        return
    end
    self:_hideRageFovDraw()
    if not cfg.aimbot then
        self:_hideFovDraw()
        return
    end
    self:_ensureFovDraw()
    if not self._fovAim then
        return
    end
    self._fovAim.Position = cam.ViewportSize * 0.5
    self._fovAim.Radius = self:fovRadiusPx(cfg.aimbotFov or 90)
    self._fovAim.Visible = self._fovAim.Radius > 2
end

function AimCombat:_rageShotInterval()
    local cfg = self.app.config.aim
    return math.clamp((cfg and cfg.ragebotFireInterval) or 0.12, 0.05, 0.5)
end

function AimCombat:_rageAutoFire()
    local cfg = self.app.config.aim
    if cfg and cfg.ragebotAutoFire == false then
        return
    end
    local now = os.clock()
    if now - (self._lastRageShot or 0) < self:_rageShotInterval() then
        return
    end
    self._lastRageShot = now
    local pp = self.app.placeProfile
    if pp and pp.invokePredictShot then
        pcall(pp.invokePredictShot)
    end
end

function AimCombat:_render(dt)
    local cfg = self.app.config.aim
    self:_drawFov()
    local cam = workspace.CurrentCamera
    if not cam or not cfg then
        return
    end
    if cfg.ragebot then
        local _, aimPos = self:_pickTarget(cfg.ragebotFov or 110, true)
        if not aimPos then
            return
        end
        cam.CFrame = CFrame.lookAt(cam.CFrame.Position, aimPos)
        self:_rageAutoFire()
        return
    end
    if not cfg.aimbot then
        return
    end
    local _, aimPos = self:_pickTarget(cfg.aimbotFov or 90, self:_requireVisible())
    if not aimPos then
        return
    end
    local smooth = math.clamp(cfg.aimbotSmooth or 12, 1, 100)
    local alpha = math.clamp(dt * smooth, 0, 1)
    local cur = cam.CFrame
    local goal = CFrame.lookAt(cur.Position, aimPos)
    cam.CFrame = cur:Lerp(goal, alpha)
end

function AimCombat:_spinTick(dt)
    local cfg = self.app.config.aim
    if not cfg or not cfg.spin then
        self._spinYaw = nil
        return
    end
    local lp = self.app.localPlayer
    local char = lp and lp.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then
        return
    end
    if self._spinYaw == nil then
        self._spinYaw = select(2, root.CFrame:ToEulerAnglesYXZ())
    end
    self._spinYaw += dt * (cfg.spinSpeed or 24)
    local pos = root.Position
    root.CFrame = CFrame.new(pos) * CFrame.Angles(0, self._spinYaw, 0)
end

function AimCombat:start()
    self:stop()
    local cfg = self.app.config.aim
    if not cfg then
        return
    end
    local needRender = cfg.aimbot or cfg.ragebot or cfg.drawFov
    if needRender then
        self._renderConn = self.app.services.RunService.RenderStepped:Connect(function(dt)
            self:_render(dt)
        end)
    end
    if cfg.spin then
        self._tickConn = self.app.services.RunService.Heartbeat:Connect(function(dt)
            self:_spinTick(dt)
        end)
    end
end

function AimCombat:stop()
    self:_hideFovDraw()
    self:_hideRageFovDraw()
    if self._renderConn then
        self._renderConn:Disconnect()
        self._renderConn = nil
    end
    if self._tickConn then
        self._tickConn:Disconnect()
        self._tickConn = nil
    end
    self._spinYaw = nil
end

return AimCombat