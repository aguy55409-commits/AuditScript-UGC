local AuditEsp = {}
AuditEsp.__index = AuditEsp

function AuditEsp.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
        _draw = {},
    }, AuditEsp)
end

function AuditEsp:_ensureDraw()
    if self._draw.screen then
        return
    end
    if not Drawing or not Drawing.new then
        return
    end
    self._draw.screen = Drawing.new("Square")
    self._draw.screen.Visible = false
    self._draw.screen.Thickness = 1
    self._draw.screen.Filled = false

    self._draw.head = Drawing.new("Circle")
    self._draw.head.Visible = false
    self._draw.head.Filled = true
    self._draw.head.NumSides = 12
    self._draw.head.Radius = 5

    self._draw.lines = {}
end

function AuditEsp:_hideAll()
    if self._draw.screen then
        self._draw.screen.Visible = false
    end
    if self._draw.head then
        self._draw.head.Visible = false
    end
    for _, ln in ipairs(self._draw.lines or {}) do
        ln.Visible = false
    end
end

function AuditEsp:_worldToScreen(pos)
    local cam = workspace.CurrentCamera
    if not cam then
        return nil, false
    end
    local v, on = cam:WorldToViewportPoint(pos)
    return Vector2.new(v.X, v.Y), on and v.Z > 0
end

function AuditEsp:start()
    self:stop()
    self:_ensureDraw()
    self._conn = self.app.services.RunService.RenderStepped:Connect(function()
        local cfg = self.app.config.visual
        if not cfg or not cfg.espEnabled then
            self:_hideAll()
            return
        end
        if not Drawing then
            return
        end

        local lp = self.app.localPlayer
        local cam = workspace.CurrentCamera
        if not cam then
            return
        end

        local nearest = nil
        for _, plr in ipairs(self.app.services.Players:GetPlayers()) do
            if plr ~= lp and self.app.team:isEnemy(plr) and plr.Character then
                local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
                if hrp and (hrp.Position - cam.CFrame.Position).Magnitude <= (cfg.maxDistance or 400) then
                    nearest = plr
                    break
                end
            end
        end

        self:_hideAll()
        if not nearest or not nearest.Character then
            return
        end

        local color = self.app.team:colorFor(nearest)
        local char = nearest.Character
        local rig = self.app.playerRig
        local vis = self.app.visibility
        local visible = vis and vis.canSeeCharacter(lp.Character, char) or true
        if not visible then
            color = Color3.fromRGB(120, 120, 120)
        end

        if cfg.headDot and self._draw.head then
            local head = rig and rig.headPart(char)
            if head then
                local p, on = self:_worldToScreen(head.Position)
                if on then
                    self._draw.head.Position = p
                    self._draw.head.Color = color
                    self._draw.head.Visible = true
                end
            end
        end

        if cfg.skeleton then
            local bones = rig and rig.bones(char) or {}
            local needed = #bones
            while #self._draw.lines < needed do
                local ln = Drawing.new("Line")
                ln.Thickness = 1.5
                ln.Visible = false
                self._draw.lines[#self._draw.lines + 1] = ln
            end
            for i, pair in ipairs(bones) do
                local a = char:FindFirstChild(pair[1])
                local b = char:FindFirstChild(pair[2])
                local ln = self._draw.lines[i]
                if a and b and ln then
                    local p1, o1 = self:_worldToScreen(a.Position)
                    local p2, o2 = self:_worldToScreen(b.Position)
                    if o1 and o2 then
                        ln.From = p1
                        ln.To = p2
                        ln.Color = color
                        ln.Visible = true
                    else
                        ln.Visible = false
                    end
                elseif ln then
                    ln.Visible = false
                end
            end
        end
    end)
end

function AuditEsp:stop()
    if self._conn then
        self._conn:Disconnect()
        self._conn = nil
    end
    self:_hideAll()
end

return AuditEsp