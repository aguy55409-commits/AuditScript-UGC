local Backtrack = {}
Backtrack.__index = Backtrack

local RAY_LEN = 2048
local MAX_SAMPLES = 48
local GREEN = Color3.fromRGB(72, 255, 128)

local TRACK_PARTS = {
    "Head",
    "UpperTorso",
    "LowerTorso",
    "Torso",
    "LeftUpperArm",
    "LeftLowerArm",
    "LeftHand",
    "RightUpperArm",
    "RightLowerArm",
    "RightHand",
    "LeftUpperLeg",
    "LeftLowerLeg",
    "LeftFoot",
    "RightUpperLeg",
    "RightLowerLeg",
    "RightFoot",
    "HumanoidRootPart",
}

function Backtrack.new(app)
    local folder = Instance.new("Folder")
    folder.Name = "AuditBacktrack"
    folder.Parent = workspace
    return setmetatable({
        app = app,
        _folder = folder,
        _history = {},
        _ghosts = {},
        _ghostParts = {},
        _hb = nil,
        _render = nil,
        _lastCrosshairPos = nil,
    }, Backtrack)
end

function Backtrack:_cfg()
    return self.app.config and self.app.config.aim
end

function Backtrack:enabled()
    local cfg = self:_cfg()
    return cfg and cfg.backtrack == true
end

function Backtrack:aimEnabled()
    local cfg = self:_cfg()
    if not cfg or not cfg.backtrack then
        return false
    end
    if cfg.backtrackAim == false then
        return false
    end
    return true
end

function Backtrack:lagSeconds()
    local cfg = self:_cfg()
    local ms = math.clamp(cfg and cfg.backtrackMs or 180, 40, 400)
    return ms / 1000
end

function Backtrack:maxHistory()
    return math.max(self:lagSeconds() + 0.08, 0.2)
end

function Backtrack:_snapshotCharacter(char)
    if not char then
        return nil
    end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then
        return nil
    end
    local parts = {}
    for _, name in ipairs(TRACK_PARTS) do
        local p = char:FindFirstChild(name)
        if p and p:IsA("BasePart") then
            parts[name] = p.CFrame
        end
    end
    if not parts.Head and not parts.UpperTorso then
        return nil
    end
    parts.HumanoidRootPart = hrp.CFrame
    return {
        t = os.clock(),
        parts = parts,
    }
end

function Backtrack:_pruneHistory(entry)
    local cutoff = os.clock() - self:maxHistory()
    local samples = entry.samples
    while #samples > 0 and samples[1].t < cutoff do
        table.remove(samples, 1)
    end
    while #samples > MAX_SAMPLES do
        table.remove(samples, 1)
    end
end

function Backtrack:_record()
    if not self:enabled() then
        return
    end
    local lp = self.app.localPlayer
    for _, plr in ipairs(self.app.services.Players:GetPlayers()) do
        if plr ~= lp and self.app.team:isEnemy(plr) and plr.Character then
            local snap = self:_snapshotCharacter(plr.Character)
            if snap then
                local uid = plr.UserId
                local entry = self._history[uid]
                if not entry then
                    entry = { samples = {}, player = plr }
                    self._history[uid] = entry
                end
                entry.player = plr
                table.insert(entry.samples, snap)
                self:_pruneHistory(entry)
            end
        end
    end
end

function Backtrack:_sampleAt(entry, lagSec)
    local samples = entry.samples
    if #samples == 0 then
        return nil
    end
    local target = os.clock() - lagSec
    local best, bestDt = nil, math.huge
    for i = #samples, 1, -1 do
        local s = samples[i]
        local dt = math.abs(s.t - target)
        if s.t <= target + 0.02 and dt < bestDt then
            bestDt = dt
            best = s
        end
    end
    if not best then
        best = samples[1]
    end
    return best
end

function Backtrack:_ensureGhost(plr, char)
    local uid = plr.UserId
    local ghost = self._ghosts[uid]
    if ghost and ghost.Parent then
        return ghost
    end
    ghost = Instance.new("Model")
    ghost.Name = "BT_" .. plr.Name
    ghost.Parent = self._folder
    local hl = Instance.new("Highlight")
    hl.Name = "AuditBTGlow"
    hl.FillColor = GREEN
    hl.OutlineColor = GREEN
    hl.FillTransparency = 0.35
    hl.OutlineTransparency = 0
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Adornee = ghost
    hl.Parent = ghost
    self._ghosts[uid] = ghost
    self._ghostParts[uid] = {}
    for _, name in ipairs(TRACK_PARTS) do
        local live = char:FindFirstChild(name)
        if live and live:IsA("BasePart") then
            local part = Instance.new("Part")
            part.Name = name
            part.Size = live.Size
            part.Anchored = true
            part.CanCollide = false
            part.CanQuery = true
            part.CanTouch = false
            part.Massless = true
            part.Transparency = 1
            part.Material = Enum.Material.ForceField
            part.Color = GREEN
            part:SetAttribute("AuditBT", true)
            part:SetAttribute("AuditBTUser", uid)
            part.Parent = ghost
            self._ghostParts[uid][name] = part
        end
    end
    return ghost
end

function Backtrack:_updateGhost(plr, entry)
    local char = plr.Character
    if not char then
        return
    end
    local snap = self:_sampleAt(entry, self:lagSeconds())
    if not snap then
        return
    end
    local ghost = self:_ensureGhost(plr, char)
    local parts = self._ghostParts[plr.UserId]
    if not parts then
        return
    end
    for name, cf in pairs(snap.parts) do
        local gp = parts[name]
        if gp then
            gp.CFrame = cf
            local live = char:FindFirstChild(name)
            if live and live:IsA("BasePart") then
                gp.Size = live.Size
            end
        end
    end
    ghost.Parent = self._folder
end

function Backtrack:_renderGhosts()
    if not self:enabled() then
        for uid in pairs(self._ghosts) do
            local g = self._ghosts[uid]
            if g then
                g.Parent = nil
            end
        end
        return
    end
    local seen = {}
    local lp = self.app.localPlayer
    for uid, entry in pairs(self._history) do
        local plr = entry.player
        if plr and plr.Parent and plr ~= lp and self.app.team:isEnemy(plr) and plr.Character then
            seen[uid] = true
            self:_updateGhost(plr, entry)
        end
    end
    for uid, ghost in pairs(self._ghosts) do
        if not seen[uid] then
            ghost.Parent = nil
        end
    end
end

function Backtrack:_ghostPartList()
    local list = {}
    for _, parts in pairs(self._ghostParts) do
        for _, part in pairs(parts) do
            if part and part.Parent then
                list[#list + 1] = part
            end
        end
    end
    return list
end

function Backtrack:raycastGhosts(origin, direction)
    if not self:enabled() then
        return nil, nil
    end
    local ghosts = self:_ghostPartList()
    if #ghosts == 0 then
        return nil, nil
    end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Include
    params.FilterDescendantsInstances = ghosts
    params.IgnoreWater = true
    local hit = workspace:Raycast(origin, direction * RAY_LEN, params)
    if not hit or not hit.Instance then
        return nil, nil
    end
    if hit.Instance:GetAttribute("AuditBT") ~= true then
        return nil, nil
    end
    local aimPos = hit.Position
    if hit.Instance.Name == "Head" or hit.Instance:IsA("BasePart") then
        aimPos = hit.Instance.Position
    end
    return aimPos, hit.Instance
end

function Backtrack:crosshairGhostPos()
    local cam = workspace.CurrentCamera
    if not cam then
        return nil
    end
    local pos = self:raycastGhosts(cam.CFrame.Position, cam.CFrame.LookVector)
    self._lastCrosshairPos = pos
    return pos
end

function Backtrack:crosshairOnGhost()
    return typeof(self:crosshairGhostPos()) == "Vector3"
end

function Backtrack:pickFireAimPos()
    local cross = self:crosshairGhostPos()
    if cross then
        return cross
    end
    return self._lastCrosshairPos
end

function Backtrack:prepareServerFire(payload)
    if not self:aimEnabled() or type(payload) ~= "table" then
        return payload
    end
    local pos = self:pickFireAimPos()
    if typeof(pos) ~= "Vector3" then
        return payload
    end
    local patch = self.app.fireAimPatch
    local sa = self.app.silentAim
    local fallback
    if patch and patch.payloadOrigin then
        local cam = workspace.CurrentCamera
        local origin = cam and cam.CFrame.Position
        if sa and sa._shotOrigin then
            origin = sa:_shotOrigin(cam) or origin
        end
        fallback = patch.payloadOrigin(payload, origin)
    end
    if patch and patch.applyToPayload then
        patch.applyToPayload(payload, pos, fallback)
    end
    return payload
end

function Backtrack:_destroyGhost(uid)
    local ghost = self._ghosts[uid]
    if ghost then
        pcall(function()
            ghost:Destroy()
        end)
        self._ghosts[uid] = nil
        self._ghostParts[uid] = nil
    end
    self._history[uid] = nil
end

function Backtrack:_clearAll()
    for uid in pairs(self._ghosts) do
        self:_destroyGhost(uid)
    end
    self._history = {}
    self._lastCrosshairPos = nil
end

function Backtrack:start()
    self:stop()
    if not self:enabled() then
        return
    end
    local profile = self.app.placeProfile
    if self:aimEnabled() then
        if profile and profile.ensureWeaponHooks then
            profile.ensureWeaponHooks()
        end
        if profile and profile.syncNetEventHook then
            pcall(profile.syncNetEventHook)
        end
    end
    self._hb = self.app.services.RunService.Heartbeat:Connect(function()
        self:_record()
    end)
    self._render = self.app.services.RunService.RenderStepped:Connect(function()
        self:_renderGhosts()
        if self:aimEnabled() then
            self:crosshairGhostPos()
        end
    end)
end

function Backtrack:stop()
    if self._hb then
        self._hb:Disconnect()
        self._hb = nil
    end
    if self._render then
        self._render:Disconnect()
        self._render = nil
    end
    self:_clearAll()
    if self.app.placeProfile and self.app.placeProfile.syncNetEventHook then
        pcall(self.app.placeProfile.syncNetEventHook)
    end
end

return Backtrack