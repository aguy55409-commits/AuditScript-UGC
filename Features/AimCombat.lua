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
    }, AimCombat)
end

function AimCombat:zeroSpreadState(weaponState)
    if not weaponState then
        return
    end
    weaponState.bloom = 0
    if weaponState.shotInBurst ~= nil then
        weaponState.shotInBurst = 0
    end
    if type(weaponState.stability) == "table" then
        for k, v in pairs(weaponState.stability) do
            if type(v) == "number" then
                weaponState.stability[k] = 0
            end
        end
    elseif type(weaponState.stability) == "number" then
        weaponState.stability = 0
    end
end

function AimCombat:zeroSpreadResult(shotResult)
    if type(shotResult) ~= "table" then
        return
    end
    shotResult.bloom = 0
    if type(shotResult.stability) == "number" then
        shotResult.stability = 0
    elseif type(shotResult.stability) == "table" then
        for k, v in pairs(shotResult.stability) do
            if type(v) == "number" then
                shotResult.stability[k] = 0
            end
        end
    end
    if type(shotResult.after) == "table" then
        self:zeroSpreadState(shotResult.after)
    end
end

function AimCombat:_maintainNoSpread()
    local cfg = self.app.config.aim
    if not cfg or not cfg.noSpread then
        return
    end
    if type(getgc) ~= "function" then
        if self.app.placeProfile._lastWeaponState then
            self:zeroSpreadState(self.app.placeProfile._lastWeaponState)
        end
        return
    end
    for _, v in ipairs(getgc(true)) do
        if type(v) == "table" and rawget(v, "bloom") ~= nil and rawget(v, "localSeq") ~= nil then
            self:zeroSpreadState(v)
        end
    end
end

function AimCombat:_bestTarget()
    local cfg = self.app.config.aim
    if not cfg then
        return nil, nil
    end
    local lp = self.app.localPlayer
    local cam = workspace.CurrentCamera
    if not cam or not lp or not lp.Character then
        return nil, nil
    end
    local fovRad = math.rad(cfg.aimbotFov or 120)
    local best, bestPos, bestAng = nil, nil, math.huge
    local look = cam.CFrame.LookVector
    local origin = cam.CFrame.Position
    for _, plr in ipairs(self.app.services.Players:GetPlayers()) do
        if plr ~= lp and self.app.team:isEnemy(plr) and plr.Character then
            local part = partForName(plr.Character, cfg.aimPart or "Head")
            if part then
                local pos = part.Position
                local dir = (pos - origin).Unit
                local ang = math.acos(math.clamp(look:Dot(dir), -1, 1))
                if ang <= fovRad and ang < bestAng then
                    if not cfg.aimVisibleOnly or self.app.visibility.canSeeCharacter(lp.Character, plr.Character) then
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

function AimCombat:_aimPoint()
    local cfg = self.app.config.aim
    if cfg.silent then
        local _, pos = self:_bestTarget()
        if pos then
            return pos
        end
    end
    local lp = self.app.localPlayer
    local cam = workspace.CurrentCamera
    if not cam or not lp or not lp.Character then
        return nil
    end
    local fovRad = math.rad(cfg.triggerFov or 8)
    local bestPos, bestAng = nil, math.huge
    local look = cam.CFrame.LookVector
    local origin = cam.CFrame.Position
    for _, plr in ipairs(self.app.services.Players:GetPlayers()) do
        if plr ~= lp and self.app.team:isEnemy(plr) and plr.Character then
            local part = partForName(plr.Character, cfg.aimPart or "Head")
            if part then
                local partPos = part.Position
                local dir = (partPos - origin).Unit
                local ang = math.acos(math.clamp(look:Dot(dir), -1, 1))
                if ang <= fovRad and ang < bestAng then
                    local visOk = not cfg.triggerVisibleOnly
                        or self.app.visibility.canSeeCharacter(lp.Character, plr.Character)
                    if visOk then
                        bestAng = ang
                        bestPos = partPos
                    end
                end
            end
        end
    end
    return bestPos
end

function AimCombat:_predictModifier(weaponState, shotTime, flag1, look, flag2)
    local cfg = self.app.config.aim
    if not cfg then
        return nil
    end
    if cfg.noSpread then
        self:zeroSpreadState(weaponState)
    end
    local aimPoint = nil
    if cfg.silent then
        aimPoint = self:_aimPoint()
    end
    if not aimPoint then
        return cfg.noSpread and { noSpread = true } or nil
    end
    local cam = workspace.CurrentCamera
    local origin = cam and cam.CFrame.Position or weaponState and Vector3.zero
    local newLook = aimLookTable(look, aimPoint, origin)
    return { look = newLook, noSpread = cfg.noSpread, aimPoint = aimPoint }
end

function AimCombat:_render(dt)
    local cfg = self.app.config.aim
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
        self._spinBaseY = nil
        self._spinYaw = nil
        return
    end
    local lp = self.app.localPlayer
    local char = lp and lp.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not root or not hum then
        return
    end
    if self._spinBaseY == nil then
        self._spinBaseY = root.Position.Y
        self._spinYaw = select(2, root.CFrame:ToEulerAnglesYXZ())
    end
    self._spinYaw = (self._spinYaw or 0) + dt * (cfg.spinSpeed or 24)
    local pos = root.Position
    pos = Vector3.new(pos.X, self._spinBaseY, pos.Z)
    root.CFrame = CFrame.new(pos) * CFrame.Angles(0, self._spinYaw, 0)
    hum.AutoRotate = false
    hum.PlatformStand = false
end

function AimCombat:_heartbeat(dt)
    self:_spinTick(dt)
    self:_maintainNoSpread()
    local cfg = self.app.config.aim
    if not cfg or not cfg.trigger then
        return
    end
    local aimPos = self:_aimPoint()
    if not aimPos then
        return
    end
    local cd = cfg.triggerCooldown or 0.1
    local now = os.clock()
    if now - self._lastTrigger < cd then
        return
    end
    local profile = self.app.placeProfile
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
    if cfg.aimbot or cfg.noSpread then
        self._renderConn = self.app.services.RunService.RenderStepped:Connect(function(dt)
            if cfg.aimbot then
                self:_render(dt)
            end
            if cfg.noSpread then
                self:_maintainNoSpread()
            end
        end)
    end
    if cfg.trigger or cfg.silent or cfg.noSpread or cfg.spin then
        self._tickConn = self.app.services.RunService.Heartbeat:Connect(function(dt)
            self:_heartbeat(dt)
        end)
    end
    if profile.ensureWeaponHooks then
        profile.ensureWeaponHooks()
    end
end

function AimCombat:stop()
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
end

AimCombat.aimLookTable = aimLookTable

return AimCombat