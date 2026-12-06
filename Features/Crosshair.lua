local Crosshair = {}
Crosshair.__index = Crosshair

function Crosshair.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
        _lines = {},
    }, Crosshair)
end

function Crosshair:_destroyDraw()
    for _, d in ipairs(self._lines) do
        pcall(function()
            d:Remove()
        end)
    end
    table.clear(self._lines)
end

function Crosshair:_ensureDraw()
    if #self._lines >= 4 or not Drawing or not Drawing.new then
        return
    end
    self:_destroyDraw()
    for _ = 1, 4 do
        local l = Drawing.new("Line")
        l.Thickness = 2
        l.Visible = false
        table.insert(self._lines, l)
    end
end

function Crosshair:_frame()
    local cfg = self.app.config.visual
    if not cfg or not cfg.crosshair then
        for _, l in ipairs(self._lines) do
            l.Visible = false
        end
        return
    end
    self:_ensureDraw()
    if #self._lines < 4 then
        return
    end
    local cam = workspace.CurrentCamera
    if not cam then
        return
    end
    local center = cam.ViewportSize * 0.5
    local size = math.clamp(cfg.crosshairSize or 6, 2, 24)
    local gap = math.clamp(cfg.crosshairGap or 4, 0, 20)
    local col = cfg.crosshairColor or Color3.fromRGB(255, 255, 255)
    local lines = {
        { center + Vector2.new(gap, 0), center + Vector2.new(gap + size, 0) },
        { center - Vector2.new(gap, 0), center - Vector2.new(gap + size, 0) },
        { center + Vector2.new(0, gap), center + Vector2.new(0, gap + size) },
        { center - Vector2.new(0, gap), center - Vector2.new(0, gap + size) },
    }
    for i, seg in ipairs(lines) do
        local l = self._lines[i]
        l.From = seg[1]
        l.To = seg[2]
        l.Color = col
        l.Visible = true
    end
end

function Crosshair:start()
    self:stop()
    self._conn = self.app.services.RunService.RenderStepped:Connect(function()
        self:_frame()
    end)
end

function Crosshair:stop()
    if self._conn then
        self._conn:Disconnect()
        self._conn = nil
    end
    self:_destroyDraw()
end

return Crosshair