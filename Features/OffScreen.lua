local OffScreen = {}
OffScreen.__index = OffScreen

local function releaseEntry(entry)
    if entry.arrow then
        pcall(function()
            entry.arrow:Remove()
        end)
    end
    if entry.label then
        pcall(function()
            entry.label:Remove()
        end)
    end
end

local function edgePosition(cam, worldPos, inset)
    local vp, onScreen = cam:WorldToViewportPoint(worldPos)
    inset = inset or 28
    local size = cam.ViewportSize
    local cx, cy = size.X * 0.5, size.Y * 0.5
    if onScreen and vp.Z > 0 then
        if vp.X >= inset and vp.X <= size.X - inset and vp.Y >= inset and vp.Y <= size.Y - inset then
            return nil
        end
    end
    local dx = vp.X - cx
    local dy = vp.Y - cy
    if vp.Z < 0 then
        dx, dy = -dx, -dy
    end
    if math.abs(dx) < 1e-3 and math.abs(dy) < 1e-3 then
        dy = -1
    end
    local scale = math.huge
    if dx ~= 0 then
        local s = (dx > 0 and (size.X - inset - cx) or (inset - cx)) / dx
        if s > 0 then
            scale = math.min(scale, s)
        end
    end
    if dy ~= 0 then
        local s = (dy > 0 and (size.Y - inset - cy) or (inset - cy)) / dy
        if s > 0 then
            scale = math.min(scale, s)
        end
    end
    if scale == math.huge then
        scale = 1
    end
    return Vector2.new(cx + dx * scale, cy + dy * scale), math.atan2(dy, dx)
end

function OffScreen.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
        _marks = {},
    }, OffScreen)
end

function OffScreen:_ensureMark(player)
    local m = self._marks[player]
    if m then
        return m
    end
    if not Drawing or not Drawing.new then
        return nil
    end
    local arrow = Drawing.new("Triangle")
    arrow.Filled = true
    arrow.Visible = false
    arrow.Thickness = 1
    local label = Drawing.new("Text")
    label.Center = true
    label.Outline = true
    label.Size = 14
    label.Visible = false
    m = { arrow = arrow, label = label }
    self._marks[player] = m
    return m
end

function OffScreen:_clearAll()
    for plr, entry in pairs(self._marks) do
        releaseEntry(entry)
        self._marks[plr] = nil
    end
end

function OffScreen:_frame()
    local cfg = self.app.config.visual
    if not cfg or not cfg.offScreen then
        self:_clearAll()
        return
    end
    local cam = workspace.CurrentCamera
    local lp = self.app.localPlayer
    if not cam or not lp then
        return
    end
    local inset = cfg.offScreenInset or 36
    local seen = {}
    for _, plr in ipairs(self.app.services.Players:GetPlayers()) do
        if plr ~= lp and self.app.team:isEnemy(plr) and plr.Character then
            local hum = plr.Character:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                local head = plr.Character:FindFirstChild("Head")
                    or plr.Character:FindFirstChild("HumanoidRootPart")
                if head then
                    seen[plr] = true
                    local pos, rot = edgePosition(cam, head.Position, inset)
                    local mark = self:_ensureMark(plr)
                    if mark and pos then
                        local col = self.app.team:colorFor(plr)
                        local sz = cfg.offScreenSize or 12
                        mark.arrow.Color = col
                        mark.arrow.PointA = pos + Vector2.new(math.cos(rot), math.sin(rot)) * sz
                        mark.arrow.PointB = pos
                            + Vector2.new(math.cos(rot + 2.4), math.sin(rot + 2.4)) * (sz * 0.85)
                        mark.arrow.PointC = pos
                            + Vector2.new(math.cos(rot - 2.4), math.sin(rot - 2.4)) * (sz * 0.85)
                        mark.arrow.Visible = true
                        mark.label.Text = plr.DisplayName:sub(1, 8)
                        mark.label.Color = col
                        mark.label.Position = pos + Vector2.new(0, sz + 10)
                        mark.label.Visible = true
                    elseif mark then
                        mark.arrow.Visible = false
                        mark.label.Visible = false
                    end
                end
            end
        end
    end
    for plr, entry in pairs(self._marks) do
        if not seen[plr] then
            if entry.arrow then
                entry.arrow.Visible = false
            end
            if entry.label then
                entry.label.Visible = false
            end
        end
    end
end

function OffScreen:start()
    self:stop()
    self._conn = self.app.services.RunService.RenderStepped:Connect(function()
        self:_frame()
    end)
end

function OffScreen:stop()
    if self._conn then
        self._conn:Disconnect()
        self._conn = nil
    end
    self:_clearAll()
end

return OffScreen