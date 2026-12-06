local Visibility = nil

local CombatAudit = {}
CombatAudit.__index = CombatAudit

function CombatAudit.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
        _spin = 0,
    }, CombatAudit)
end

function CombatAudit:setVisibility(mod)
    Visibility = mod
end

function CombatAudit:_nearestEnemy()
    local lp = self.app.localPlayer
    local cam = workspace.CurrentCamera
    if not cam or not lp.Character then
        return nil
    end
    local best, bestAng = nil, math.huge
    local look = cam.CFrame.LookVector
    for _, plr in ipairs(self.app.services.Players:GetPlayers()) do
        if plr ~= lp and self.app.team:isEnemy(plr) and plr.Character then
            local head = plr.Character:FindFirstChild("Head")
            local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
            local pos = (head and head.Position) or (hrp and hrp.Position)
            if pos then
                local dir = (pos - cam.CFrame.Position).Unit
                local ang = math.acos(math.clamp(look:Dot(dir), -1, 1))
                if ang < bestAng then
                    bestAng = ang
                    best = plr
                end
            end
        end
    end
    return best, bestAng
end

function CombatAudit:_tick(dt)
    local cfg = self.app.config.combat
    if not cfg then
        return
    end
    local lp = self.app.localPlayer
    local char = lp.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local cam = workspace.CurrentCamera

    if cfg.spinProbe and root and hum then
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
    elseif hum then
        if self._spinBaseY ~= nil then
            hum.AutoRotate = true
            self._spinBaseY = nil
            self._spinYaw = nil
        end
    end

    local target, angle = self:_nearestEnemy()
    if not target then
        return
    end

    local visMod = Visibility or self.app.visibility
    local canSee = visMod and visMod.canSeeCharacter(char, target.Character) or false

    if cfg.visibleCheck and self.app._visAcc == nil then
        self.app._visAcc = 0
    end
    if cfg.visibleCheck then
        self.app._visAcc = (self.app._visAcc or 0) + dt
        if self.app._visAcc >= (cfg.metricsInterval or 0.25) then
            self.app._visAcc = 0
            self.app.report:add(
                "VisibleCheck",
                string.format(
                    "%s visible=%s angle=%.1fdeg",
                    target.Name,
                    tostring(canSee),
                    math.deg(angle or 0)
                )
            )
        end
    end

    if cfg.aimMetrics then
        self.app._aimAcc = (self.app._aimAcc or 0) + dt
        if self.app._aimAcc >= (cfg.metricsInterval or 0.25) then
            self.app._aimAcc = 0
            self.app.report:add(
                "AimMetric",
                string.format("nearest=%s delta=%.2fdeg visible=%s", target.Name, math.deg(angle or 0), tostring(canSee))
            )
        end
    end

    if cfg.triggerDryRun and angle and math.deg(angle) < 2.5 then
        self.app.report:add(
            "TriggerDryRun",
            string.format("WOULD_FIRE on %s visible=%s (no auto fire)", target.Name, tostring(canSee))
        )
    end

    if cfg.silentHitProbe and not cfg.silentProbeDryRunOnly then
        -- Live probe only after PlaceProfile.fireTestShot is wired by devs.
        local profile = self.app.placeProfile
        if profile.fireTestShot and target.Character then
            local head = target.Character:FindFirstChild("Head")
            if head and not canSee then
                local origin = workspace.CurrentCamera.CFrame.Position
                local fakeDir = (head.Position - origin)
                local camDir = workspace.CurrentCamera.CFrame.LookVector
                if fakeDir.Magnitude > 0.1 then
                    local ok = profile.fireTestShot(origin, fakeDir.Unit)
                    self.app.report:add(
                        "SilentProbe",
                        string.format(
                            "fired off-camera toward %s accepted=%s",
                            target.Name,
                            tostring(ok)
                        )
                    )
                end
                _ = camDir
            end
        end
    elseif cfg.silentHitProbe and cfg.silentProbeDryRunOnly then
        self.app._silentAcc = (self.app._silentAcc or 0) + dt
        if self.app._silentAcc >= 1.5 then
            self.app._silentAcc = 0
            if not canSee then
                self.app.report:add(
                    "SilentProbeDry",
                    string.format(
                        "off-camera LOS blocked to %s — wire PlaceProfile.fireTestShot for live probe",
                        target.Name
                    )
                )
            end
        end
    end
end

function CombatAudit:start()
    self:stop()
    self._conn = self.app.services.RunService.Heartbeat:Connect(function(dt)
        self:_tick(dt)
    end)
end

function CombatAudit:stop()
    if self._conn then
        self._conn:Disconnect()
        self._conn = nil
    end
    self._spin = 0
    self._spinBaseY = nil
    self._spinYaw = nil
end

return CombatAudit