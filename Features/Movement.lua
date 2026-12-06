local Movement = {}
Movement.__index = Movement

function Movement.new(app)
    return setmetatable({
        app = app,
        _hb = nil,
        _savedSpeed = nil,
        _savedJump = nil,
    }, Movement)
end

function Movement:_cfg()
    return self.app.config.movement
end

function Movement:_camCfg()
    return self.app.config.camera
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
        hum.WalkSpeed = cfg.walkSpeed
    elseif self._savedSpeed then
        hum.WalkSpeed = self._savedSpeed
        self._savedSpeed = nil
    end
    if cfg.jumpBoost and type(cfg.jumpPower) == "number" and cfg.jumpPower > 0 then
        if self._savedJump == nil then
            self._savedJump = hum.JumpPower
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
    self._hb = self.app.services.RunService.Heartbeat:Connect(function()
        self:_applySpeed()
    end)
end

function Movement:stop()
    if self._hb then
        self._hb:Disconnect()
        self._hb = nil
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