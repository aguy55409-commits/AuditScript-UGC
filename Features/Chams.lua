local Chams = {}
Chams.__index = Chams

function Chams.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
        _highlights = {},
    }, Chams)
end

function Chams:_clear(userId)
    local h = self._highlights[userId]
    if h then
        pcall(function()
            h:Destroy()
        end)
        self._highlights[userId] = nil
    end
end

function Chams:_clearAll()
    for uid in pairs(self._highlights) do
        self:_clear(uid)
    end
end

function Chams:_ensure(plr, char, color, cfg)
    local h = self._highlights[plr.UserId]
    if not h or not h.Parent then
        h = Instance.new("Highlight")
        h.Name = "AuditCham"
        h.Parent = char
        self._highlights[plr.UserId] = h
    end
    h.Adornee = char
    h.FillColor = color
    h.OutlineColor = color
    h.FillTransparency = cfg.chamFill or 0.55
    h.OutlineTransparency = cfg.chamOutline or 0
    h.DepthMode = cfg.chamThroughWalls and Enum.HighlightDepthMode.AlwaysOnTop
        or Enum.HighlightDepthMode.Occluded
end

function Chams:_frame()
    local cfg = self.app.config.visual
    if not cfg or not cfg.chams then
        self:_clearAll()
        return
    end
    local lp = self.app.localPlayer
    if not lp then
        return
    end
    local seen = {}
    for _, plr in ipairs(self.app.services.Players:GetPlayers()) do
        if plr ~= lp and self.app.team:isEnemy(plr) and plr.Character then
            local hum = plr.Character:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                seen[plr.UserId] = true
                local color = self.app.team:colorFor(plr)
                self:_ensure(plr, plr.Character, color, cfg)
            end
        end
    end
    for uid in pairs(self._highlights) do
        if not seen[uid] then
            self:_clear(uid)
        end
    end
end

function Chams:start()
    self:stop()
    self._conn = self.app.services.RunService.RenderStepped:Connect(function()
        self:_frame()
    end)
end

function Chams:stop()
    if self._conn then
        self._conn:Disconnect()
        self._conn = nil
    end
    self:_clearAll()
end

return Chams