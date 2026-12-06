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
    if cfg.wallbang and not cfg.aimVisibleOnly then
        return false
    end
    return cfg.aimVisibleOnly == true
end

function AimCombat:_canSeeTarget(lp, targetChar, aimPart)
    if not self:_requireVisible() then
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

function AimCombat:_pickTarget(fovDeg, visibleOnly)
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
    for _, plr in ipairs(self.app.services.Players:GetPlayers()) do
        if plr ~= lp and self.app.team:isEnemy(plr) and plr.Character and isLivingCharacter(plr.Character) then
            local part = partForName(plr.Character, cfg.aimPart or "Head")
            if part then
                local pos = part.Position
                local dir = (pos - origin).Unit
                local ang = math.acos(math.clamp(look:Dot(dir), -1, 1))
                if ang <= fovRad then
                    if not visibleOnly or self:_canSeeTarget(lp, plr.Character, part) then
                        if ang < bestScore then
                            bestScore = ang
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

function AimCombat:_drawFov()
    local cfg = self.app.config.aim
    if not cfg or not cfg.drawFov or not cfg.aimbot then
        self:_hideFovDraw()
        return
    end
    self:_ensureFovDraw()
    local cam = workspace.CurrentCamera
    if not cam or not self._fovAim then
        return
    end
    self._fovAim.Position = cam.ViewportSize * 0.5
    self._fovAim.Radius = self:fovRadiusPx(cfg.aimbotFov or 90)
    self._fovAim.Visible = self._fovAim.Radius > 2
end

function AimCombat:_render(dt)
    local cfg = self.app.config.aim
    self:_drawFov()
    if not cfg or not cfg.aimbot then
        return
    end
    local cam = workspace.CurrentCamera
    if not cam then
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
    local needRender = cfg.aimbot or cfg.drawFov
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