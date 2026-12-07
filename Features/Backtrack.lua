--[[ Lag-style backtrack: aim at enemy positions from ~ping ms ago; optional shotTime offset. ]]

local Backtrack = {}
Backtrack.__index = Backtrack

local MAX_SAMPLES = 64

local function partWorldPos(cf)
    if typeof(cf) == "CFrame" then
        return cf.Position
    end
    return nil
end

function Backtrack.new(app)
    return setmetatable({
        app = app,
        _history = {},
        _hb = nil,
        _lastAimPos = nil,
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
    return self:enabled()
end

function Backtrack:lagMs()
    local cfg = self:_cfg()
    return math.clamp(cfg and cfg.backtrackMs or 400, 50, 600)
end

function Backtrack:lagSeconds()
    return self:lagMs() / 1000
end

function Backtrack:_snapshotCharacter(char)
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then
        return nil
    end
    local head = char:FindFirstChild("Head")
    local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
    if not head and not torso then
        return nil
    end
    local parts = {}
    if head then
        parts.Head = head.CFrame
    end
    if torso then
        parts.Torso = torso.CFrame
    end
    parts.HumanoidRootPart = hrp.CFrame
    return {
        t = os.clock(),
        parts = parts,
    }
end

function Backtrack:_prune(entry)
    local cutoff = os.clock() - (self:lagSeconds() + 0.15)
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
                self:_prune(entry)
            end
        end
    end
end

function Backtrack:_sampleAt(entry, lagSec)
    if not entry or #entry.samples == 0 then
        return nil
    end
    local target = os.clock() - lagSec
    local best, bestDt = nil, math.huge
    for i = #entry.samples, 1, -1 do
        local s = entry.samples[i]
        local dt = math.abs(s.t - target)
        if dt < bestDt then
            bestDt = dt
            best = s
        end
    end
    return best
end

function Backtrack:_aimPartName()
    local cfg = self:_cfg()
    local name = cfg and cfg.aimPart or "Head"
    if name == "Torso" or name == "UpperTorso" then
        return "Torso"
    end
    if name == "HumanoidRootPart" then
        return "HumanoidRootPart"
    end
    return "Head"
end

function Backtrack:_lagPosForPlayer(plr)
    local entry = self._history[plr.UserId]
    if not entry then
        return nil
    end
    local snap = self:_sampleAt(entry, self:lagSeconds())
    if not snap or not snap.parts then
        return nil
    end
    local key = self:_aimPartName()
    local cf = snap.parts[key] or snap.parts.Head or snap.parts.Torso or snap.parts.HumanoidRootPart
    return partWorldPos(cf)
end

function Backtrack:_centerScreenRay()
    local cam = workspace.CurrentCamera
    if not cam then
        return nil, nil
    end
    local vs = cam.ViewportSize
    return cam:ViewportPointToRay(vs.X * 0.5, vs.Y * 0.5)
end

function Backtrack:_playerFromInstance(inst)
    if not inst then
        return nil
    end
    local model = inst:FindFirstAncestorOfClass("Model")
    if not model then
        return nil
    end
    return self.app.services.Players:GetPlayerFromCharacter(model)
end

function Backtrack:_centerHitsEnemy()
    local lp = self.app.localPlayer
    local cam = workspace.CurrentCamera
    if not cam or not lp or not lp.Character then
        return nil
    end
    local ray = self:_centerScreenRay()
    if not ray then
        return nil
    end
    local cfg = self:_cfg()
    local maxDist = math.clamp(cfg and cfg.triggerbotMaxDistance or 650, 40, 2500)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignore = { lp.Character, cam }
    for _, child in ipairs(cam:GetChildren()) do
        ignore[#ignore + 1] = child
    end
    params.FilterDescendantsInstances = ignore
    params.IgnoreWater = true
    local hit = workspace:Raycast(ray.Origin, ray.Direction * maxDist, params)
    if not hit or not hit.Instance then
        return nil
    end
    local plr = self:_playerFromInstance(hit.Instance)
    if not plr or plr == lp or not self.app.team:isEnemy(plr) then
        return nil
    end
    local ts = self.app.targetSelect
    if ts and ts.isLiving and not ts.isLiving(plr.Character) then
        return nil
    end
    return plr
end

function Backtrack:pickFireAimPos()
    if not self:enabled() then
        return nil
    end
    local plr = self:_centerHitsEnemy()
    if not plr then
        return self._lastAimPos
    end
    local pos = self:_lagPosForPlayer(plr)
    if typeof(pos) == "Vector3" then
        self._lastAimPos = pos
        return pos
    end
    return nil
end

function Backtrack:crosshairOnLagTarget()
    return typeof(self:pickFireAimPos()) == "Vector3"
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
    local lagSec = self:lagSeconds()
    if type(payload.shotTime) == "number" and lagSec > 0 then
        payload.shotTime = payload.shotTime - lagSec * 0.85
    end
    return payload
end

function Backtrack:start()
    self:stop()
    if not self:enabled() then
        return
    end
    local profile = self.app.placeProfile
    if profile and profile.ensureWeaponHooks then
        profile.ensureWeaponHooks()
    end
    if profile and profile.syncNetEventHook then
        pcall(profile.syncNetEventHook)
    end
    self._hb = self.app.services.RunService.Heartbeat:Connect(function()
        self:_record()
    end)
end

function Backtrack:stop()
    if self._hb then
        self._hb:Disconnect()
        self._hb = nil
    end
    self._history = {}
    self._lastAimPos = nil
    if self.app.placeProfile and self.app.placeProfile.syncNetEventHook then
        pcall(self.app.placeProfile.syncNetEventHook)
    end
end

return Backtrack