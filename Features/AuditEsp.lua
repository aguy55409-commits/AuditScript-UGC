local AuditEsp = {}
AuditEsp.__index = AuditEsp

function AuditEsp.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
        _pools = {},
    }, AuditEsp)
end

function AuditEsp:_worldToScreen(pos)
    local cam = workspace.CurrentCamera
    if not cam then
        return nil, false
    end
    local v, on = cam:WorldToViewportPoint(pos)
    return Vector2.new(v.X, v.Y), on and v.Z > 0
end

function AuditEsp:_getPool(userId, boneCount, headDot)
    local pool = self._pools[userId]
    if not pool then
        pool = { head = nil, lines = {} }
        self._pools[userId] = pool
    end
    if headDot and not pool.head then
        pool.head = Drawing.new("Circle")
        pool.head.Visible = false
        pool.head.Filled = true
        pool.head.NumSides = 12
        pool.head.Radius = 2
    end
    while #pool.lines < boneCount do
        local ln = Drawing.new("Line")
        ln.Thickness = 1.5
        ln.Visible = false
        pool.lines[#pool.lines + 1] = ln
    end
    return pool
end

function AuditEsp:_hidePool(pool)
    if pool.head then
        pool.head.Visible = false
    end
    for _, ln in ipairs(pool.lines) do
        ln.Visible = false
    end
end

function AuditEsp:_hideAll()
    for _, pool in pairs(self._pools) do
        self:_hidePool(pool)
    end
end

function AuditEsp:_removePool(userId)
    local pool = self._pools[userId]
    if not pool then
        return
    end
    pcall(function()
        if pool.head then
            pool.head:Remove()
        end
        for _, ln in ipairs(pool.lines) do
            ln:Remove()
        end
    end)
    self._pools[userId] = nil
end

function AuditEsp:_collectTargets(cfg, lp, cam)
    local out = {}
    local camPos = cam.CFrame.Position
    local maxDist = cfg.maxDistance or 400
    for _, plr in ipairs(self.app.services.Players:GetPlayers()) do
        if plr ~= lp and self.app.team:isEnemy(plr) then
            local char = plr.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if hrp and (hrp.Position - camPos).Magnitude <= maxDist then
                out[#out + 1] = plr
            end
        end
    end
    return out
end

function AuditEsp:_drawPlayer(plr, cfg, lp)
    local char = plr.Character
    if not char then
        return
    end
    local rig = self.app.playerRig
    local bones = rig and rig.bones(char) or {}
    local boneCount = #bones
    if boneCount == 0 then
        return
    end

    local pool = self:_getPool(plr.UserId, boneCount, cfg.headDot)
    local color = self.app.team:colorFor(plr)
    local vis = self.app.visibility
    local visible = vis and vis.canSeeCharacter(lp.Character, char) or true
    if not visible then
        color = Color3.fromRGB(120, 120, 120)
    end

    if cfg.headDot and pool.head then
        pool.head.Radius = cfg.headDotRadius or 2
        local head = rig and rig.headPart(char)
        if head then
            local p, on = self:_worldToScreen(head.Position)
            if on then
                pool.head.Position = p
                pool.head.Color = color
                pool.head.Visible = true
            else
                pool.head.Visible = false
            end
        else
            pool.head.Visible = false
        end
    elseif pool.head then
        pool.head.Visible = false
    end

    if cfg.skeleton then
        for i, pair in ipairs(bones) do
            local a = char:FindFirstChild(pair[1])
            local b = char:FindFirstChild(pair[2])
            local ln = pool.lines[i]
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
        for i = boneCount + 1, #pool.lines do
            pool.lines[i].Visible = false
        end
    else
        for _, ln in ipairs(pool.lines) do
            ln.Visible = false
        end
    end
end

function AuditEsp:start()
    self:stop()
    if not Drawing or not Drawing.new then
        return
    end
    self._conn = self.app.services.RunService.RenderStepped:Connect(function()
        local cfg = self.app.config.visual
        if not cfg or not cfg.espEnabled then
            self:_hideAll()
            return
        end

        local lp = self.app.localPlayer
        local cam = workspace.CurrentCamera
        if not cam or not lp then
            self:_hideAll()
            return
        end

        local targets = self:_collectTargets(cfg, lp, cam)
        local active = {}
        for _, plr in ipairs(targets) do
            active[plr.UserId] = true
            self:_drawPlayer(plr, cfg, lp)
        end

        for userId in pairs(self._pools) do
            if not active[userId] then
                self:_hidePool(self._pools[userId])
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
    for userId in pairs(self._pools) do
        self:_removePool(userId)
    end
    self._pools = {}
end

return AuditEsp