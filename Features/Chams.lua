local Chams = {}
Chams.__index = Chams

local R15_PARTS = {
    Head = true,
    UpperTorso = true,
    LowerTorso = true,
    LeftUpperArm = true,
    LeftLowerArm = true,
    LeftHand = true,
    RightUpperArm = true,
    RightLowerArm = true,
    RightHand = true,
    LeftUpperLeg = true,
    LeftLowerLeg = true,
    LeftFoot = true,
    RightUpperLeg = true,
    RightLowerLeg = true,
    RightFoot = true,
    Torso = true,
    ["Left Arm"] = true,
    ["Right Arm"] = true,
    ["Left Leg"] = true,
    ["Right Leg"] = true,
}

local function isBodyPart(inst, char)
    if not inst:IsA("BasePart") then
        return false
    end
    if inst == char:FindFirstChild("HumanoidRootPart") then
        return false
    end
    local parent = inst.Parent
    if not parent or parent:IsA("Accessory") or parent:IsA("Tool") then
        return false
    end
    if not inst:IsDescendantOf(char) then
        return false
    end
    return R15_PARTS[inst.Name] == true
end

function Chams.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
        _highlights = {},
        _touchedParts = {},
    }, Chams)
end

function Chams:_mode(cfg)
    local m = cfg and cfg.chamMode
    if type(m) == "string" and m ~= "" then
        return m
    end
    local mat = cfg and cfg.chamMaterial
    if mat == "Highlight" or mat == "Default" or mat == nil then
        return "Smooth"
    end
    return "Material"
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
    if part:GetAttribute("AuditChamBaseR") == nil then
        part:SetAttribute("AuditChamBaseR", part.Color.R)
        part:SetAttribute("AuditChamBaseG", part.Color.G)
        part:SetAttribute("AuditChamBaseB", part.Color.B)
    end
end

function Chams:_ensureHighlight(plr, char, color, cfg, style)
    local h = self._highlights[plr.UserId]
    if not h or not h.Parent then
        h = Instance.new("Highlight")
        h.Name = "AuditCham"
        h.Parent = char
        self._highlights[plr.UserId] = h
    end
    h.Adornee = char
    h.FillColor = color
    h.OutlineColor = color:Lerp(Color3.new(1, 1, 1), 0.2)
    h.DepthMode = cfg.chamThroughWalls and Enum.HighlightDepthMode.AlwaysOnTop
        or Enum.HighlightDepthMode.Occluded
    local fill = math.clamp(cfg.chamFill or 0.42, 0, 0.95)
    local outline = math.clamp(cfg.chamOutline or 0.15, 0, 1)
    if style == "Outline" then
        h.FillTransparency = 0.92
        h.OutlineTransparency = outline
    elseif style == "Material" then
        h.FillTransparency = 1
        h.OutlineTransparency = math.clamp(outline, 0, 0.4)
    else
        h.FillTransparency = fill
        h.OutlineTransparency = outline
    end
end

function Chams:_applyMaterialChams(plr, char, color, cfg)
    local matName = cfg.chamMaterial or "ForceField"
    local mp = self.app.materialPresets
    local enumMat = mp and mp.toEnum(matName) or Enum.Material.ForceField
    if matName == "Highlight" or matName == "Default" then
        enumMat = Enum.Material.ForceField
    end
    local uid = plr.UserId
    local list = self._touchedParts[uid]
    if not list then
        list = {}
        self._touchedParts[uid] = list
    end
    local seen = {}
    local trans = math.clamp((cfg.chamFill or 0.42) + 0.35, 0.45, 0.92)
    for _, inst in ipairs(char:GetDescendants()) do
        if isBodyPart(inst, char) then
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
            inst.Color = color
            inst.Transparency = trans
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

function Chams:_ensure(plr, char, color, cfg)
    local mode = self:_mode(cfg)
    if mode == "Material" then
        self:_applyMaterialChams(plr, char, color, cfg)
        self:_ensureHighlight(plr, char, color, cfg, "Material")
    else
        self:_clearParts(plr.UserId)
        self:_ensureHighlight(plr, char, color, cfg, mode)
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
                local color = self.app.team:colorFor(plr)
                self:_ensure(plr, plr.Character, color, cfg)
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