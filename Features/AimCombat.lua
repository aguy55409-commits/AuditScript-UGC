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
        _spreadHandle = nil,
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
    if cfg.rage or cfg.wallbang or cfg.wallbangOnly then
        return false
    end
    return cfg.aimVisibleOnly == true
end

function AimCombat:_pickTarget(fovDeg, visibleOnly, preferDistance)
    local cfg = self.app.config.aim
    if not cfg then
        return nil, nil
    end
    local lp = self.app.localPlayer
    local cam = workspace.CurrentCamera
    if not cam or not lp or not lp.Character then
        return nil, nil
    end
    local fovRad = math.rad(fovDeg or 90)
    local best, bestPos, bestScore = nil, nil, math.huge
    local look = cam.CFrame.LookVector
    local origin = cam.CFrame.Position
    for _, plr in ipairs(self.app.services.Players:GetPlayers()) do
        if plr ~= lp and self.app.team:isEnemy(plr) and plr.Character and isLivingCharacter(plr.Character) then
            local part = partForName(plr.Character, cfg.aimPart or "Head")
            if part then
                local pos = part.Position
                local dir = (pos - origin).Unit
                local ang = math.acos(math.clamp(look:Dot(dir), -1, 1))
                if ang <= fovRad then
                    local visible = self.app.visibility.canSeeCharacter(lp.Character, plr.Character)
                    if cfg.wallbangOnly and visible then
                        -- wallbang-only: skip line-of-sight targets
                    elseif not visibleOnly or visible then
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
    return self:_pickTarget(cfg.rageFov or 360, self:_requireVisible(), true)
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
        self._fovRage.Radius = self:fovRadiusPx(cfg.rageFov or 360)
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

function AimCombat:_aimCameraAt(aimPos, instant)
    local cam = workspace.CurrentCamera
    if not cam or not aimPos then
        return
    end
    local cur = cam.CFrame
    local goal = CFrame.lookAt(cur.Position, aimPos)
    if instant then
        cam.CFrame = goal
    else
        local cfg = self.app.config.aim
        local smooth = math.clamp(cfg.aimbotSmooth or 12, 1, 100)
        local alpha = math.clamp(0.016 * smooth, 0, 1)
        cam.CFrame = cur:Lerp(goal, alpha)
    end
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
    local profile = self.app.placeProfile
    if profile.fireAt and profile.fireAt(aimPos) then
        self._lastRageShot = now
    end
end

function AimCombat:_render(dt)
    local cfg = self.app.config.aim
    self:_drawFov()
    if not cfg then
        return
    end
    local cam = workspace.CurrentCamera
    if not cam then
        return
    end
    if cfg.rage then
        local _, aimPos = self:getRageTarget()
        if aimPos then
            self:_aimCameraAt(aimPos, true)
            self:_tryRageShoot(aimPos)
        end
        return
    end
    if not cfg.aimbot then
        return
    end
    local _, aimPos = self:_pickTarget(cfg.aimbotFov or 90, self:_requireVisible(), false)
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

function AimCombat:_spreadModifier(ws, shotTime, flag1, look, flag2)
    local SpreadUtil = self.app.spreadUtil
    if SpreadUtil and SpreadUtil.configOn() then
        SpreadUtil.zeroWeaponState(ws)
    end
    return nil
end

function AimCombat:_bindSpread()
    if self._spreadHandle then
        return
    end
    local profile = self.app.placeProfile
    if not profile.addPredictModifier then
        return
    end
    local fn = function(...)
        return self:_spreadModifier(...)
    end
    self._spreadMod = fn
    self._spreadHandle = profile.addPredictModifier(fn)
    profile.ensureWeaponHooks()
end

function AimCombat:_unbindSpread()
    if self._spreadHandle then
        pcall(function()
            self._spreadHandle:Disconnect()
        end)
        self._spreadHandle = nil
    end
end

function AimCombat:_syncSpread()
    local cfg = self.app.config.aim
    if cfg and cfg.noSpread then
        self:_bindSpread()
    else
        self:_unbindSpread()
    end
end

function AimCombat:start()
    self:stop()
    local cfg = self.app.config.aim
    if not cfg then
        return
    end
    self:_syncSpread()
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
end

function AimCombat:stop()
    self:_hideFovDraw()
    self:_unbindSpread()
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