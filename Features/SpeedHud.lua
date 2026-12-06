local SpeedHud = {}
SpeedHud.__index = SpeedHud

function SpeedHud.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
        _label = nil,
    }, SpeedHud)
end

function SpeedHud:_ensureLabel()
    if self._label then
        return self._label
    end
    if not Drawing or not Drawing.new then
        return nil
    end
    local t = Drawing.new("Text")
    t.Size = 16
    t.Outline = true
    t.Center = false
    t.Visible = false
    self._label = t
    return t
end

function SpeedHud:_tick()
    local cfg = self.app.config.movement
    if not cfg or not cfg.speedHud then
        if self._label then
            self._label.Visible = false
        end
        return
    end
    local label = self:_ensureLabel()
    if not label then
        return
    end
    local lp = self.app.localPlayer
    local char = lp and lp.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not root or not hum then
        label.Visible = false
        return
    end
    local vel = root.AssemblyLinearVelocity
    local horiz = Vector3.new(vel.X, 0, vel.Z).Magnitude
    local state = hum:GetState().Name
    label.Position = Vector2.new(12, 12)
    label.Text = string.format(
        "Speed %.1f | WS %.0f | %s",
        horiz,
        hum.WalkSpeed,
        state
    )
    label.Color = Color3.fromRGB(180, 230, 255)
    label.Visible = true
end

function SpeedHud:start()
    self:stop()
    self._conn = self.app.services.RunService.RenderStepped:Connect(function()
        self:_tick()
    end)
end

function SpeedHud:stop()
    if self._conn then
        self._conn:Disconnect()
        self._conn = nil
    end
    if self._label then
        pcall(function()
            self._label:Remove()
        end)
        self._label = nil
    end
end

return SpeedHud