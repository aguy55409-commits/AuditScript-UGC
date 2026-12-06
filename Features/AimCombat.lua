local RAGE_CAM_STEP = "AuditRageCamera"

local AimCombat = {}
AimCombat.__index = AimCombat

local function partForName(character, name)
    if not character then
        return nil
    end
    if name == "Head" then
        return character:FindFirstChild("Head")
    end
    if name == "Torso" or name == "UpperTorso" then
        return character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
    end
    return character:FindFirstChild("HumanoidRootPart")
end

local function isLivingCharacter(character)
    if not character then
        return false
    end
    local hum = character:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then
        return false
    end
    local ok, state = pcall(function()
        return hum:GetState()
    end)
    if ok and state == Enum.HumanoidStateType.Dead then
        return false
    end
    return true
end

function AimCombat.new(app)
    return setmetatable({
        app = app,
        _renderConn = nil,
        _tickConn = nil,
        _spinYaw = nil,
        _fovAim = nil,
        _fovRage = nil,
        _lastRageShot = 0,
        _savedCam = nil,
        _rageCamBound = false,
        _rageAimPos = nil,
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

function AimCombat:_rageRequireVisible()
    local cfg = self.app.config.aim
    if not cfg then
        return true
    end
    return cfg.rageVisibleOnly ~= false
end

function AimCombat:_canSeeTarget(lp, targetChar, aimPart)
    if not self:_rageRequireVisible() and not self:_requireVisible() then
        return true
    end
    local vis = self.app.visibility
    if vis and vis.canSeeCharacterPart and aimPart then
        return vis.canSeeCharacterPart(lp.Character, targetChar, aimPart)
    end
    if vis and vis.canSeeCharacter then
        return vis.canSeeCharacter(lp.Character, targetChar)
    end
    return false
end

function AimCombat:_pickTarget(fovDeg, visibleOnly, preferDistance, forceVisible)
    local cfg = self.app.config.aim
    if not cfg then
        return nil, nil
    end
    local lp = self.app.localPlayer
    local cam = workspace.CurrentCamera
    if not cam or not lp or not lp.Character then
        return nil, nil
    end
    local fovRad = math.rad(math.clamp(fovDeg or 90, 5, 360))
    local best, bestPos, bestScore = nil, nil, math.huge
    local look = cam.CFrame.LookVector
    local origin = cam.CFrame.Position
    local needVis = forceVisible or visibleOnly
    for _, plr in ipairs(self.app.services.Players:GetPlayers()) do
        if plr ~= lp and self.app.team:isEnemy(plr) and plr.Character and isLivingCharacter(plr.Character) then
            local part = partForName(plr.Character, cfg.aimPart or "Head")
            if part then
                local pos = part.Position
                local dir = (pos - origin).Unit
                local ang = math.acos(math.clamp(look:Dot(dir), -1, 1))
                if ang <= fovRad then
                    if not needVis or self:_canSeeTarget(lp, plr.Character, part) then
                        local score = preferDistance and (pos - origin).Magnitude or ang
                        if score < bestScore then
                            bestScore = score
                            best = plr
                            bestPos = pos
                        end
                    end
                end
            end
        end
    end
    return best, bestPos
end

function AimCombat:getRageTarget()
    local cfg = self.app.config.aim
    if not cfg or not cfg.rage then
        return nil, nil
    end
    local preferDist = cfg.ragePreferClosest ~= false
    local fov = math.clamp(cfg.rageFov or 90, 15, 360)
    return self:_pickTarget(fov, false, preferDist, true)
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
    if not self._fovRage then
        local c = Drawing.new("Circle")
        c.Thickness = 1.5
        c.Filled = false
        c.NumSides = 64
        c.Color = Color3.fromRGB(255, 70, 70)
        c.Visible = false
        self._fovRage = c
    end
end

function AimCombat:_hideFovDraw()
    if self._fovAim then
        self._fovAim.Visible = false
    end
    if self._fovRage then
        self._fovRage.Visible = false
    end
end

function AimCombat:_drawFov()
    local cfg = self.app.config.aim
    if not cfg or not cfg.drawFov then
        self:_hideFovDraw()
        return
    end
    self:_ensureFovDraw()
    local cam = workspace.CurrentCamera
    if not cam then
        return
    end
    local center = cam.ViewportSize * 0.5
    if cfg.rage and self._fovRage then
        self._fovRage.Position = center
        self._fovRage.Radius = self:fovRadiusPx(cfg.rageFov or 90)
        self._fovRage.Visible = self._fovRage.Radius > 2
        if self._fovAim then
            self._fovAim.Visible = false
        end
    elseif cfg.aimbot and self._fovAim then
        self._fovAim.Position = center
        self._fovAim.Radius = self:fovRadiusPx(cfg.aimbotFov or 90)
        self._fovAim.Visible = self._fovAim.Radius > 2
        if self._fovRage then
            self._fovRage.Visible = false
        end
    else
        self:_hideFovDraw()
    end
end

function AimCombat:_saveCamState(cam, hum)
    if self._savedCam then
        return
    end
    self._savedCam = {
        cameraType = cam.CameraType,
        cameraSubject = cam.CameraSubject,
        autoRotate = hum and hum.AutoRotate,
    }
end

function AimCombat:_restoreCamState()
    if not self._savedCam then
        return
    end
    local cam = workspace.CurrentCamera
    local lp = self.app.localPlayer
    local hum = lp and lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
    pcall(function()
        if cam then
            if self._savedCam.cameraType then
                cam.CameraType = self._savedCam.cameraType
            end
            if self._savedCam.cameraSubject then
                cam.CameraSubject = self._savedCam.cameraSubject
            end
        end
    end)
    if hum and self._savedCam.autoRotate ~= nil then
        hum.AutoRotate = self._savedCam.autoRotate
    end
    self._savedCam = nil
end

function AimCombat:_rageThirdPerson(aimPos)
    local cfg = self.app.config.aim
    local lp = self.app.localPlayer
    local char = lp and lp.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local cam = workspace.CurrentCamera
    if not hum or not root or not cam then
        return
    end
    self:_saveCamState(cam, hum)
    hum.AutoRotate = true
    cam.CameraType = Enum.CameraType.Scriptable
    cam.CameraSubject = hum

    local dist = cfg.rageCamDistance or 14
    local hip = hum.HipHeight + (cfg.rageCamHeight or 1.25)
    local pivot = root.Position + Vector3.new(0, hip, 0)
    local focus = aimPos or (pivot + root.CFrame.LookVector * 12)
    local back = root.CFrame.LookVector
    local flat = Vector3.new(-back.X, 0, -back.Z)
    if aimPos then
        local toTarget = Vector3.new(aimPos.X - pivot.X, 0, aimPos.Z - pivot.Z)
        if toTarget.Magnitude > 0.1 then
            flat = -toTarget.Unit
        end
    end
    if flat.Magnitude < 0.05 then
        flat = Vector3.new(0, 0, 1)
    else
        flat = flat.Unit
    end
    local camPos = pivot + flat * dist + Vector3.new(0, cfg.rageCamElev or 0.35, 0)
    cam.CFrame = CFrame.lookAt(camPos, focus)
end

function AimCombat:_bindRageCamera()
    if self._rageCamBound then
        return
    end
    self._rageCamBound = true
    self.app.services.RunService:BindToRenderStep(
        RAGE_CAM_STEP,
        Enum.RenderPriority.Camera.Value + 2,
        function()
            local cfg = self.app.config.aim
            if not cfg or not cfg.rage then
                return
            end
            self:_rageThirdPerson(self._rageAimPos)
        end
    )
end

function AimCombat:_unbindRageCamera()
    if not self._rageCamBound then
        return
    end
    self._rageCamBound = false
    pcall(function()
        self.app.services.RunService:UnbindFromRenderStep(RAGE_CAM_STEP)
    end)
end

function AimCombat:_simulateFire()
    local ok = pcall(function()
        local vim = game:GetService("VirtualInputManager")
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(800, 600)
        local x, y = vp.X * 0.5, vp.Y * 0.5
        vim:SendMouseButtonEvent(x, y, 0, true, game, 1)
        vim:SendMouseButtonEvent(x, y, 0, false, game, 1)
    end)
    return ok
end

function AimCombat:_tryRageShoot(aimPos)
    local cfg = self.app.config.aim
    if not cfg or not cfg.rage or not cfg.rageAutoShoot or not aimPos then
        return
    end
    local rate = cfg.rageShootRate or 0.09
    local now = os.clock()
    if now - self._lastRageShot < rate then
        return
    end
    local fired = self:_simulateFire()
    if not fired then
        local profile = self.app.placeProfile
        fired = profile and profile.fireAt and profile.fireAt(aimPos)
    end
    if fired then
        self._lastRageShot = now
    end
end

function AimCombat:_render(dt)
    local cfg = self.app.config.aim
    self:_drawFov()
    if not cfg then
        return
    end
    if cfg.rage then
        self:_bindRageCamera()
        local _, aimPos = self:getRageTarget()
        self._rageAimPos = aimPos
        if aimPos then
            self:_tryRageShoot(aimPos)
        end
        return
    end
    self._rageAimPos = nil
    self:_unbindRageCamera()
    self:_restoreCamState()
    if not cfg.aimbot then
        return
    end
    local cam = workspace.CurrentCamera
    if not cam then
        return
    end
    local _, aimPos = self:_pickTarget(cfg.aimbotFov or 90, self:_requireVisible(), false, false)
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
    local needRender = cfg.aimbot or cfg.rage or cfg.drawFov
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
    if cfg.rage then
        self:_bindRageCamera()
    end
end

function AimCombat:stop()
    self:_hideFovDraw()
    self._rageAimPos = nil
    self:_unbindRageCamera()
    self:_restoreCamState()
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