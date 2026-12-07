local Movement = {}
Movement.__index = Movement

function Movement.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
        _charConn = nil,
        _humConn = nil,
        _savedSpeed = nil,
        _savedJump = nil,
    }, Movement)
end

function Movement:_cfg()
    return self.app.config.movement
end

function Movement:_bindHumanoid(hum)
    if self._humConn then
        self._humConn:Disconnect()
        self._humConn = nil
    end
    if not hum then
        return
    end
    self._savedSpeed = nil
    self._savedJump = nil
    self._humConn = hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
        self:_applySpeed()
    end)
end

function Movement:_applySpeed()
    local cfg = self:_cfg()
    local lp = self.app.localPlayer
    local char = lp and lp.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum or not cfg then
        return
    end
    if cfg.walkSpeedBoost and type(cfg.walkSpeed) == "number" and cfg.walkSpeed > 0 then
        if self._savedSpeed == nil then
            self._savedSpeed = hum.WalkSpeed
        end
        if hum.WalkSpeed ~= cfg.walkSpeed then
            hum.WalkSpeed = cfg.walkSpeed
        end
        local root = char:FindFirstChild("HumanoidRootPart")
        if root and hum.MoveDirection.Magnitude > 0.05 then
            local target = cfg.walkSpeed
            local vel = root.AssemblyLinearVelocity
            local horiz = Vector3.new(vel.X, 0, vel.Z)
            local desired = hum.MoveDirection.Unit * target
            if horiz.Magnitude < target * 0.72 then
                root.AssemblyLinearVelocity = Vector3.new(desired.X, vel.Y, desired.Z)
            end
        end
    elseif self._savedSpeed then
        hum.WalkSpeed = self._savedSpeed
        self._savedSpeed = nil
    end
    if cfg.jumpBoost and type(cfg.jumpPower) == "number" and cfg.jumpPower > 0 then
        if self._savedJump == nil then
            self._savedJump = hum.JumpPower
        end
        if hum.UseJumpPower ~= true then
            hum.UseJumpPower = true
        end
        hum.JumpPower = cfg.jumpPower
    elseif self._savedJump then
        hum.JumpPower = self._savedJump
        self._savedJump = nil
    end
end

function Movement:start()
    self:stop()
    local third = self.app.thirdPerson
    if third then
        third:start()
    end
    local hud = self.app.speedHud
    if hud then
        hud:start()
    end
    local lp = self.app.localPlayer
    if lp and lp.Character then
        local hum = lp.Character:FindFirstChildOfClass("Humanoid")
        self:_bindHumanoid(hum)
        self:_applySpeed()
    end
    self._charConn = lp and lp.CharacterAdded:Connect(function(char)
        local hum = char:WaitForChild("Humanoid", 8)
        if hum then
            self:_bindHumanoid(hum)
            self:_applySpeed()
        end
    end)
    self._conn = self.app.services.RunService.RenderStepped:Connect(function()
        self:_applySpeed()
    end)
end

function Movement:stop()
    if self._conn then
        self._conn:Disconnect()
        self._conn = nil
    end
    if self._charConn then
        self._charConn:Disconnect()
        self._charConn = nil
    end
    if self._humConn then
        self._humConn:Disconnect()
        self._humConn = nil
    end
    local lp = self.app.localPlayer
    local char = lp and lp.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        if self._savedSpeed then
            hum.WalkSpeed = self._savedSpeed
        end
        if self._savedJump then
            hum.JumpPower = self._savedJump
        end
    end
    self._savedSpeed = nil
    self._savedJump = nil
    if self.app.thirdPerson then
        self.app.thirdPerson:stop()
    end
    if self.app.speedHud then
        self.app.speedHud:stop()
    end
end

return Movement