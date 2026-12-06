local WorldEsp = {}
WorldEsp.__index = WorldEsp

local KEYWORDS = {
    "bomb",
    "spike",
    "site",
    "plant",
    "defuse",
    "objective",
    "payload",
    "explosive",
    "c4",
}

local function nameMatches(name)
    local n = string.lower(name)
    for _, word in ipairs(KEYWORDS) do
        if string.find(n, word, 1, true) then
            return true
        end
    end
    return false
end

function WorldEsp.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
        _targets = {},
        _lastScan = 0,
        _lines = {},
    }, WorldEsp)
end

function WorldEsp:_hideLines()
    for _, ln in ipairs(self._lines) do
        ln.Visible = false
    end
end

function WorldEsp:_getLine(i)
    while #self._lines < i do
        local ln = Drawing.new("Line")
        ln.Thickness = 1.5
        ln.Visible = false
        self._lines[#self._lines + 1] = ln
    end
    return self._lines[i]
end

function WorldEsp:_scan()
    local now = os.clock()
    if now - self._lastScan < 2.5 then
        return
    end
    self._lastScan = now
    self._targets = {}
    local cam = workspace.CurrentCamera
    local camPos = cam and cam.CFrame.Position
    for _, inst in ipairs(workspace:GetDescendants()) do
        if inst:IsA("BasePart") and nameMatches(inst.Name) then
            if not camPos or (inst.Position - camPos).Magnitude < 800 then
                self._targets[#self._targets + 1] = { part = inst }
            end
        elseif inst:IsA("Model") and nameMatches(inst.Name) then
            local ok, cf, size = pcall(function()
                return inst:GetBoundingBox()
            end)
            if ok and cf and size and (not camPos or (cf.Position - camPos).Magnitude < 800) then
                self._targets[#self._targets + 1] = { cf = cf, size = size, name = inst.Name }
            end
        end
    end
end

function WorldEsp:_corners(cf, size)
    local hx, hy, hz = size.X * 0.5, size.Y * 0.5, size.Z * 0.5
    local offs = {
        Vector3.new(-hx, -hy, -hz),
        Vector3.new(hx, -hy, -hz),
        Vector3.new(hx, -hy, hz),
        Vector3.new(-hx, -hy, hz),
        Vector3.new(-hx, hy, -hz),
        Vector3.new(hx, hy, -hz),
        Vector3.new(hx, hy, hz),
        Vector3.new(-hx, hy, hz),
    }
    local out = {}
    for _, o in ipairs(offs) do
        out[#out + 1] = cf:PointToWorldSpace(o)
    end
    return out
end

function WorldEsp:_partCorners(part)
    local cf, size = part.CFrame, part.Size
    return self:_corners(cf, size)
end

function WorldEsp:_drawBox(corners, color, lineStart)
    local cam = workspace.CurrentCamera
    if not cam then
        return lineStart
    end
    local screen = {}
    for _, w in ipairs(corners) do
        local p, on = cam:WorldToViewportPoint(w)
        screen[#screen + 1] = { Vector2.new(p.X, p.Y), on and p.Z > 0 }
    end
    local edges = {
        { 1, 2 },
        { 2, 3 },
        { 3, 4 },
        { 4, 1 },
        { 5, 6 },
        { 6, 7 },
        { 7, 8 },
        { 8, 5 },
        { 1, 5 },
        { 2, 6 },
        { 3, 7 },
        { 4, 8 },
    }
    local idx = lineStart
    for _, e in ipairs(edges) do
        local a, b = screen[e[1]], screen[e[2]]
        if a[2] and b[2] then
            idx += 1
            local ln = self:_getLine(idx)
            ln.From = a[1]
            ln.To = b[1]
            ln.Color = color
            ln.Visible = true
        end
    end
    return idx
end

function WorldEsp:_frame()
    local cfg = self.app.config.visual
    if not cfg or not cfg.worldEsp then
        self:_hideLines()
        return
    end
    if not Drawing or not Drawing.new then
        return
    end
    self:_scan()
    local color = cfg.worldEspColor or Color3.fromRGB(255, 200, 60)
    local lineIdx = 0
    for _, t in ipairs(self._targets) do
        local corners
        if type(t) == "table" and t.part then
            corners = self:_partCorners(t.part)
        elseif type(t) == "table" and t.cf then
            corners = self:_corners(t.cf, t.size)
        end
        if corners then
            lineIdx = self:_drawBox(corners, color, lineIdx)
        end
    end
    for i = lineIdx + 1, #self._lines do
        self._lines[i].Visible = false
    end
end

function WorldEsp:start()
    self:stop()
    if not Drawing or not Drawing.new then
        return
    end
    self._conn = self.app.services.RunService.RenderStepped:Connect(function()
        self:_frame()
    end)
end

function WorldEsp:stop()
    if self._conn then
        self._conn:Disconnect()
        self._conn = nil
    end
    for _, ln in ipairs(self._lines) do
        pcall(function()
            ln:Remove()
        end)
    end
    self._lines = {}
    self._targets = {}
end

return WorldEsp