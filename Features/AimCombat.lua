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

local function cloneLook(look)
    if type(look) ~= "table" then
        return {}
    end
    if table.clone then
        return table.clone(look)
    end
    local t = {}
    for k, v in pairs(look) do
        t[k] = v
    end
    return t
end

local function aimLookTable(look, targetPos, origin)
    local delta = targetPos - origin
    if delta.Magnitude < 0.05 then
        return look
    end
    local dir = delta.Unit
    local out = cloneLook(look)
    if out.x ~= nil or out.y ~= nil or out.z ~= nil then
        out.x, out.y, out.z = dir.X, dir.Y, dir.Z
    end
    if out.lookX ~= nil or out.lookY ~= nil or out.lookZ ~= nil then
        out.lookX, out.lookY, out.lookZ = dir.X, dir.Y, dir.Z
    end
    if out.forward ~= nil then
        out.forward = dir
    end
    if out.direction ~= nil then
        out.direction = dir
    end
    if out.dir ~= nil then
        out.dir = dir
    end
    if out.yaw ~= nil then
        out.yaw = math.atan2(-dir.X, -dir.Z)
    end
    if out.pitch ~= nil then
        out.pitch = math.asin(math.clamp(dir.Y, -1, 1))
    end
    if out.x == nil and out.lookX == nil and out.forward == nil and out.direction == nil then
        out.x, out.y, out.z = dir.X, dir.Y, dir.Z
    end
    return out
end

function AimCombat.new(app)
    return setmetatable({
        app = app,
        _renderConn = nil,
        _tickConn = nil,
        _predictHandle = nil,
        _lastTrigger = 0,
        _spinYaw = nil,
        _fovAim = nil,
        _fovSilent = nil,
        _activeSilentPoint = nil,
    }, AimCombat)
end

function AimCombat:getSilentAimPoint()
    return self._activeSilentPoint
end

function AimCombat:_refreshSilentTarget()
    local cfg = self.app.config.aim
    if cfg and cfg.silent then
        self._activeSilentPoint = self:_silentTarget()
    else
        self._activeSilentPoint = nil
    end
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

function AimCombat:_screenCenter()
    local cam = workspace.CurrentCamera
    if not cam then
        return nil
    end
    return Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)
end

function AimCombat:_centerScreenRay()
    local cam = workspace.CurrentCamera
    if not cam then
        return nil, nil
    end
    local center = self:_screenCenter()
    local ray = cam:ViewportPointToRay(center.X, center.Y)
    return ray.Origin, ray.Direction
end

function AimCombat:_playerFromHit(instance)
    if not instance then
        return nil, nil
    end
    local model = instance:FindFirstAncestorOfClass("Model")
    if not model then
        return nil, nil
    end
    if not model:FindFirstChildOfClass("Humanoid") then
        return nil, nil
    end
    local plr = self.app.services.Players:GetPlayerFromCharacter(model)
    return plr, model
end

function AimCombat:_triggerRaycastIgnore(localChar, cam)
    local ignore = { localChar, cam }
    if cam then
        for _, child in ipairs(cam:GetChildren()) do
            ignore[#ignore + 1] = child
        end
    end
    return ignore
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
    local fovRad = math.rad(fovDeg or 90)
    local best, bestPos, bestAng = nil, nil, math.huge
    local look = cam.CFrame.LookVector
    local origin = cam.CFrame.Position
    for _, plr in ipairs(self.app.services.Players:GetPlayers()) do
        if plr ~= lp and self.app.team:isEnemy(plr) and plr.Character and isLivingCharacter(plr.Character) then
            local part = partForName(plr.Character, cfg.aimPart or "Head")
            if part then
                local pos = part.Position
                local dir = (pos - origin).Unit
                local ang = math.acos(math.clamp(look:Dot(dir), -1, 1))
                if ang <= fovRad and ang < bestAng then
                    if not visibleOnly or self.app.visibility.canSeeCharacter(lp.Character, plr.Character) then
                        bestAng = ang
                        best = plr
                        bestPos = pos
                    end
                end
            end
        end
    end
    return best, bestPos, bestAng
end

function AimCombat:_silentTarget()
    local cfg = self.app.config.aim
    if not cfg or not cfg.silent then
        return nil
    end
    local fov = cfg.silentFov or cfg.aimbotFov or 90
    local vis = cfg.silentVisibleOnly
    if vis == nil then
        vis = cfg.aimVisibleOnly
    end
    local _, pos = self:_pickTarget(fov, vis)
    return pos
end

function AimCombat:_bestTarget()
    local cfg = self.app.config.aim
    return self:_pickTarget(cfg.aimbotFov or 90, cfg.aimVisibleOnly)
end

function AimCombat:_screenPxToPart(part, center)
    local cam = workspace.CurrentCamera
    if not cam or not part then
        return nil
    end
    local sp, onScreen = cam:WorldToViewportPoint(part.Position)
    if not onScreen or sp.Z <= 0 then
        return nil
    end
    return (Vector2.new(sp.X, sp.Y) - center).Magnitude
end

--- Crosshair (viewport center) trigger — not camera-look angle or silent target.
function AimCombat:_triggerPoint()
    local cfg = self.app.config.aim
    if not cfg then
        return nil
    end
    local lp = self.app.localPlayer
    local cam = workspace.CurrentCamera
    if not cam or not lp or not lp.Character then
        return nil
    end
    local center = self:_screenCenter()
    if not center then
        return nil
    end
    local pxRadius = self:fovRadiusPx(cfg.triggerFov or 8)

    local rayOrigin, rayDir = self:_centerScreenRay()
    if rayOrigin and rayDir then
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = self:_triggerRaycastIgnore(lp.Character, cam)
        params.IgnoreWater = true
        local hit = workspace:Raycast(rayOrigin, rayDir.Unit * 2048, params)
        if hit then
            local plr, char = self:_playerFromHit(hit.Instance)
            if plr and plr ~= lp and self.app.team:isEnemy(plr) and isLivingCharacter(char) then
                local visOk = not cfg.triggerVisibleOnly
                    or self.app.visibility.canSeeCharacter(lp.Character, char)
                if visOk then
                    local aimPart = partForName(char, cfg.aimPart or "Head")
                    return (aimPart and aimPart.Position) or hit.Position
                end
            end
        end
    end

    local bestPos, bestPx = nil, math.huge
    for _, plr in ipairs(self.app.services.Players:GetPlayers()) do
        if plr ~= lp and self.app.team:isEnemy(plr) and plr.Character and isLivingCharacter(plr.Character) then
            local part = partForName(plr.Character, cfg.aimPart or "Head")
            if part then
                local pxDist = self:_screenPxToPart(part, center)
                if pxDist and pxDist <= pxRadius and pxDist < bestPx then
                    local visOk = not cfg.triggerVisibleOnly
                        or self.app.visibility.canSeeCharacter(lp.Character, plr.Character)
                    if visOk then
                        bestPx = pxDist
                        bestPos = part.Position
                    end
                end
            end
        end
    end
    return bestPos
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
    if not self._fovSilent then
        local c = Drawing.new("Circle")
        c.Thickness = 1.5
        c.Filled = false
        c.NumSides = 64
        c.Color = Color3.fromRGB(255, 120, 200)
        c.Visible = false
        self._fovSilent = c
    end
end

function AimCombat:_hideFovDraw()
    if self._fovAim then
        self._fovAim.Visible = false
    end
    if self._fovSilent then
        self._fovSilent.Visible = false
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
    if cfg.aimbot and self._fovAim then
        self._fovAim.Position = center
        self._fovAim.Radius = self:fovRadiusPx(cfg.aimbotFov or 90)
        self._fovAim.Visible = self._fovAim.Radius > 2
    elseif self._fovAim then
        self._fovAim.Visible = false
    end
    if cfg.silent and self._fovSilent then
        self._fovSilent.Position = center
        self._fovSilent.Radius = self:fovRadiusPx(cfg.silentFov or cfg.aimbotFov or 90)
        self._fovSilent.Visible = self._fovSilent.Radius > 2
    elseif self._fovSilent then
        self._fovSilent.Visible = false
    end
end

function AimCombat:_predictModifier(weaponState, shotTime, flag1, look, flag2)
    local cfg = self.app.config.aim
    if not cfg or not cfg.silent then
        return nil
    end
    local aimPoint = self._activeSilentPoint or self:_silentTarget()
    if not aimPoint then
        return nil
    end
    local cam = workspace.CurrentCamera
    local silent = self.app.silentShot
    local outLook = look
    if silent and cam then
        local origin = silent.resolveShotOrigin and silent.resolveShotOrigin(cam)
        outLook = silent.buildLookAtTarget(look, cam, aimPoint, origin)
    elseif cam then
        outLook = aimLookTable(look, aimPoint, cam.CFrame.Position)
    end
    return { look = outLook, aimPoint = aimPoint }
end

function AimCombat:_render(dt)
    local cfg = self.app.config.aim
    self:_refreshSilentTarget()
    self:_drawFov()
    if not cfg or not cfg.aimbot then
        return
    end
    local cam = workspace.CurrentCamera
    if not cam then
        return
    end
    local _, aimPos = self:_bestTarget()
    if not aimPos then
        return
    end
    local cur = cam.CFrame
    local goal = CFrame.lookAt(cur.Position, aimPos)
    local smooth = math.clamp(cfg.aimbotSmooth or 12, 1, 100)
    local alpha = math.clamp(dt * smooth, 0, 1)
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

function AimCombat:_heartbeat(dt)
    self:_spinTick(dt)
    self:_refreshSilentTarget()
    local cfg = self.app.config.aim
    if not cfg or not cfg.trigger then
        return
    end
    local aimPos = self:_triggerPoint()
    if not aimPos then
        return
    end
    local cd = cfg.triggerCooldown or 0.1
    local now = os.clock()
    if now - self._lastTrigger < cd then
        return
    end
    local profile = self.app.placeProfile
    if profile.getWeaponState then
        profile.getWeaponState()
    end
    if profile.fireWeaponAt and profile.fireWeaponAt(aimPos) then
        self._lastTrigger = now
    end
end

function AimCombat:start()
    self:stop()
    local cfg = self.app.config.aim
    if not cfg then
        return
    end
    local profile = self.app.placeProfile
    if profile.addPredictModifier then
        local mod = function(...)
            return self:_predictModifier(...)
        end
        self._predictMod = mod
        self._predictHandle = profile.addPredictModifier(mod)
    end
    if cfg.aimbot or cfg.drawFov or cfg.silent then
        self._renderConn = self.app.services.RunService.RenderStepped:Connect(function(dt)
            self:_render(dt)
        end)
    end
    if cfg.trigger or cfg.silent or cfg.spin then
        self._tickConn = self.app.services.RunService.Heartbeat:Connect(function(dt)
            self:_heartbeat(dt)
        end)
    end
    if profile.ensureWeaponHooks then
        profile.ensureWeaponHooks()
    end
    if profile.syncNetEventHook then
        profile.syncNetEventHook()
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
    if self._predictHandle then
        pcall(function()
            self._predictHandle:Disconnect()
        end)
        self._predictHandle = nil
    end
    self._spinYaw = nil
    self._activeSilentPoint = nil
    local profile = self.app.placeProfile
    if profile and profile.syncNetEventHook then
        profile.syncNetEventHook()
    end
end

AimCombat.aimLookTable = aimLookTable

return AimCombat