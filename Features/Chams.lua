local Chams = {}
Chams.__index = Chams

local function isChamPart(inst, char)
    if not inst:IsA("BasePart") then
        return false
    end
    if inst == char:FindFirstChild("HumanoidRootPart") then
        return false
    end
    local parent = inst.Parent
    if not parent then
        return false
    end
    if parent:IsA("Accessory") or parent:IsA("Tool") then
        return false
    end
    return inst:IsDescendantOf(char)
end

function Chams.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
        _highlights = {},
        _touchedParts = {},
    }, Chams)
end

function Chams:_resolveColor(cfg, teamColor)
    if cfg.chamUseTeamColor ~= false then
        return teamColor
    end
    local r = (cfg.chamColorR or 255) / 255
    local g = (cfg.chamColorG or 90) / 255
    local b = (cfg.chamColorB or 90) / 255
    return Color3.new(math.clamp(r, 0, 1), math.clamp(g, 0, 1), math.clamp(b, 0, 1))
end

function Chams:_resolveOutlineColor(cfg, fillColor)
    if cfg.chamOutlineUseFill ~= false then
        return fillColor
    end
    local r = (cfg.chamOutlineR or 255) / 255
    local g = (cfg.chamOutlineG or 255) / 255
    local b = (cfg.chamOutlineB or 255) / 255
    return Color3.new(math.clamp(r, 0, 1), math.clamp(g, 0, 1), math.clamp(b, 0, 1))
end

function Chams:_styleFlags(cfg)
    local style = cfg.chamStyle or "Highlight"
    if style == "Material" then
        return false, true
    end
    if style == "Hybrid" then
        return true, true
    end
    return true, false
end

function Chams:_clearHighlight(userId)
    local h = self._highlights[userId]
    if h then
        pcall(function()
            h:Destroy()
        end)
        self._highlights[userId] = nil
    end
end

function Chams:_restorePart(part)
    local baseT = part:GetAttribute("AuditChamBaseTrans")
    if type(baseT) == "number" then
        part.Transparency = baseT
    end
    local baseM = part:GetAttribute("AuditChamBaseMat")
    if type(baseM) == "string" and Enum.Material[baseM] then
        part.Material = Enum.Material[baseM]
    end
    local baseR = part:GetAttribute("AuditChamBaseReflect")
    if type(baseR) == "number" then
        part.Reflectance = baseR
    end
    local r = part:GetAttribute("AuditChamBaseR")
    local g = part:GetAttribute("AuditChamBaseG")
    local b = part:GetAttribute("AuditChamBaseB")
    if type(r) == "number" and type(g) == "number" and type(b) == "number" then
        part.Color = Color3.new(r, g, b)
    end
    part:SetAttribute("AuditChamBaseTrans", nil)
    part:SetAttribute("AuditChamBaseMat", nil)
    part:SetAttribute("AuditChamBaseR", nil)
    part:SetAttribute("AuditChamBaseG", nil)
    part:SetAttribute("AuditChamBaseB", nil)
    part:SetAttribute("AuditChamBaseReflect", nil)
end

function Chams:_clearParts(userId)
    local list = self._touchedParts[userId]
    if not list then
        return
    end
    for _, part in ipairs(list) do
        if part and part.Parent then
            self:_restorePart(part)
        end
    end
    self._touchedParts[userId] = nil
end

function Chams:_clearPlayer(userId)
    self:_clearHighlight(userId)
    self:_clearParts(userId)
end

function Chams:_clearAll()
    for uid in pairs(self._highlights) do
        self:_clearHighlight(uid)
    end
    for uid in pairs(self._touchedParts) do
        self:_clearParts(uid)
    end
end

function Chams:_rememberPart(part)
    if part:GetAttribute("AuditChamBaseTrans") == nil then
        part:SetAttribute("AuditChamBaseTrans", part.Transparency)
    end
    if part:GetAttribute("AuditChamBaseMat") == nil then
        part:SetAttribute("AuditChamBaseMat", part.Material.Name)
    end
    if part:GetAttribute("AuditChamBaseReflect") == nil then
        part:SetAttribute("AuditChamBaseReflect", part.Reflectance)
    end
    if part:GetAttribute("AuditChamBaseR") == nil then
        part:SetAttribute("AuditChamBaseR", part.Color.R)
        part:SetAttribute("AuditChamBaseG", part.Color.G)
        part:SetAttribute("AuditChamBaseB", part.Color.B)
    end
end

function Chams:_ensureHighlight(plr, char, fillColor, outlineColor, cfg, showFill)
    local h = self._highlights[plr.UserId]
    if not h or not h.Parent then
        h = Instance.new("Highlight")
        h.Name = "AuditCham"
        h.Parent = char
        self._highlights[plr.UserId] = h
    end
    h.Adornee = char
    h.OutlineColor = outlineColor
    h.DepthMode = cfg.chamThroughWalls and Enum.HighlightDepthMode.AlwaysOnTop
        or Enum.HighlightDepthMode.Occluded
    if showFill then
        h.FillColor = fillColor
        h.FillTransparency = cfg.chamFill or 0.55
        h.OutlineTransparency = cfg.chamOutline or 0
    else
        h.FillTransparency = 1
        h.OutlineTransparency = cfg.chamOutline or 0
    end
end

function Chams:_applyMaterialChams(plr, char, color, cfg)
    local matName = cfg.chamFillMaterial or cfg.chamMaterial or "Neon"
    local mp = self.app.materialPresets
    local enumMat = mp and mp.toEnum(matName) or Enum.Material[matName]
    if not enumMat then
        return
    end
    local uid = plr.UserId
    local list = self._touchedParts[uid]
    if not list then
        list = {}
        self._touchedParts[uid] = list
    end
    local seen = {}
    local trans = math.clamp(cfg.chamPartTransparency or cfg.chamFill or 0.55, 0, 0.95)
    local reflect = math.clamp(cfg.chamReflectance or 0, 0, 1)
    local tint = color
    if cfg.chamMaterialTint ~= false and mp then
        tint = mp.tintFor(matName, color)
    end
    for _, inst in ipairs(char:GetDescendants()) do
        if isChamPart(inst, char) then
            seen[inst] = true
            local tracked = false
            for _, p in ipairs(list) do
                if p == inst then
                    tracked = true
                    break
                end
            end
            if not tracked then
                table.insert(list, inst)
            end
            self:_rememberPart(inst)
            inst.Material = enumMat
            inst.Color = tint
            inst.Transparency = trans
            inst.Reflectance = reflect
        end
    end
    local i = 1
    while i <= #list do
        local part = list[i]
        if not part.Parent or not seen[part] then
            if part.Parent then
                self:_restorePart(part)
            end
            table.remove(list, i)
        else
            i += 1
        end
    end
end

function Chams:_ensure(plr, char, teamColor, cfg)
    local fillColor = self:_resolveColor(cfg, teamColor)
    local outlineColor = self:_resolveOutlineColor(cfg, fillColor)
    local showHighlight, useMaterial = self:_styleFlags(cfg)
    if useMaterial then
        self:_applyMaterialChams(plr, char, fillColor, cfg)
        self:_ensureHighlight(plr, char, fillColor, outlineColor, cfg, showHighlight)
    else
        self:_clearParts(plr.UserId)
        self:_ensureHighlight(plr, char, fillColor, outlineColor, cfg, true)
    end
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
                local teamColor = self.app.team:colorFor(plr)
                self:_ensure(plr, plr.Character, teamColor, cfg)
            end
        end
    end
    for uid in pairs(self._highlights) do
        if not seen[uid] then
            self:_clearPlayer(uid)
        end
    end
    for uid in pairs(self._touchedParts) do
        if not seen[uid] then
            self:_clearPlayer(uid)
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