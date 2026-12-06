local Wallbang = {}
Wallbang.__index = Wallbang

local DIRECTION_KEYS = { "direction", "dir", "forward", "look", "aim", "velocity" }

local function partForName(character, name)
    if not character then
        return nil
    end
    if name == "Head" then
        return character:FindFirstChild("Head")
    end
    if name == "Torso" or name == "UpperTorso" then
        return character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
    end
    return character:FindFirstChild("HumanoidRootPart")
end

local function living(character)
    local hum = character and character:FindFirstChildOfClass("Humanoid")
    return hum and hum.Health > 0
end

local function writeField(t, k, v)
    pcall(function()
        t[k] = v
    end)
end

function Wallbang.new(app)
    return setmetatable({
        app = app,
        _predictConn = nil,
        _rayRestore = nil,
        _targetChar = nil,
        _targetPos = nil,
        _penetrateUntil = 0,
    }, Wallbang)
end

function Wallbang:_cfg()
    return self.app.config and self.app.config.aim
end

function Wallbang:_enabled()
    local cfg = self:_cfg()
    return cfg and cfg.wallbang == true
end

function Wallbang:_penetrationActive()
    if not self:_enabled() then
        return false
    end
    local profile = self.app.placeProfile
    if profile and profile._inPredictShot then
        return self._targetChar ~= nil
    end
    return self._targetChar ~= nil and os.clock() < self._penetrateUntil
end

function Wallbang:_shotOrigin(cam)
    cam = cam or workspace.CurrentCamera
    if not cam then
        return nil
    end
    local util = self.app.viewmodelUtil
    if util and util.muzzlePosition then
        local muzzle = util.muzzlePosition(cam)
        if typeof(muzzle) == "Vector3" then
            return muzzle
        end
    end
    return cam.CFrame.Position
end

function Wallbang:_visible(lp, targetChar, part)
    local vis = self.app.visibility
    if vis and vis.canSeeCharacterPart and part then
        return vis.canSeeCharacterPart(lp.Character, targetChar, part)
    end
    if vis and vis.canSeeCharacter then
        return vis.canSeeCharacter(lp.Character, targetChar)
    end
    return true
end

function Wallbang:getTarget()
    local cfg = self:_cfg()
    if not cfg or not cfg.wallbang then
        self._targetChar = nil
        self._targetPos = nil
        return nil, nil
    end
    local lp = self.app.localPlayer
    local cam = workspace.CurrentCamera
    if not cam or not lp or not lp.Character then
        self._targetChar = nil
        self._targetPos = nil
        return nil, nil
    end
    local fovRad = math.rad(math.clamp(cfg.wallbangFov or 90, 15, 360))
    local origin = self:_shotOrigin(cam)
    local look = cam.CFrame.LookVector
    local wallOnly = cfg.wallbangOnly == true
    local bestPos, bestChar, bestAng = nil, nil, math.huge
    for _, plr in ipairs(self.app.services.Players:GetPlayers()) do
        if plr ~= lp and self.app.team:isEnemy(plr) and plr.Character and living(plr.Character) then
            local part = partForName(plr.Character, cfg.aimPart or "Head")
            if part then
                local pos = part.Position
                local dir = (pos - origin).Unit
                local ang = math.acos(math.clamp(look:Dot(dir), -1, 1))
                if ang <= fovRad then
                    local vis = self:_visible(lp, plr.Character, part)
                    if wallOnly then
                        if not vis and ang < bestAng then
                            bestAng = ang
                            bestPos = pos
                            bestChar = plr.Character
                        end
                    elseif ang < bestAng then
                        bestAng = ang
                        bestPos = pos
                        bestChar = plr.Character
                    end
                end
            end
        end
    end
    self._targetChar = bestChar
    self._targetPos = bestPos
    return bestPos, bestChar
end

function Wallbang:_directionToward(origin, aimPos)
    if typeof(origin) ~= "Vector3" or typeof(aimPos) ~= "Vector3" then
        return nil
    end
    local delta = aimPos - origin
    if delta.Magnitude < 0.05 then
        return nil
    end
    return delta.Unit
end

function Wallbang:_patchDirectionTable(tbl, origin, dir)
    if type(tbl) ~= "table" or typeof(dir) ~= "Vector3" then
        return
    end
    for _, key in ipairs(DIRECTION_KEYS) do
        if typeof(tbl[key]) == "Vector3" then
            writeField(tbl, key, dir)
        end
    end
    if type(tbl.x) == "number" then
        writeField(tbl, "x", dir.X)
        writeField(tbl, "y", dir.Y)
        writeField(tbl, "z", dir.Z)
    end
    if type(tbl.lookX) == "number" then
        writeField(tbl, "lookX", dir.X)
        writeField(tbl, "lookY", dir.Y)
        writeField(tbl, "lookZ", dir.Z)
    end
    if typeof(origin) == "Vector3" then
        if tbl.origin ~= nil then
            writeField(tbl, "origin", origin)
        end
        if tbl.from ~= nil then
            writeField(tbl, "from", origin)
        end
        if tbl.muzzle ~= nil then
            writeField(tbl, "muzzle", origin)
        end
    end
end

function Wallbang:patchFirePayload(payload)
    if not self:_enabled() or type(payload) ~= "table" then
        return
    end
    local aimPos = self._targetPos
    local targetChar = self._targetChar
    if not aimPos then
        aimPos = select(1, self:getTarget())
        targetChar = self._targetChar
    end
    if not aimPos then
        return
    end
    self._targetChar = targetChar
    local cam = workspace.CurrentCamera
    local origin = payload.origin or payload.from or payload.start or payload.muzzle
    if typeof(origin) ~= "Vector3" then
        origin = self:_shotOrigin(cam)
    end
    local dir = self:_directionToward(origin, aimPos)
    if dir then
        self:_patchDirectionTable(payload, origin, dir)
    end
    self._penetrateUntil = os.clock() + 0.2
end

function Wallbang:_onPredict(_ws, _t, _f1, look, _f2)
    if not self:_enabled() then
        return
    end
    local aimPos = select(1, self:getTarget())
    if not aimPos then
        return
    end
    local cam = workspace.CurrentCamera
    local aimUtil = self.app.aimUtil
    if not cam or not aimUtil or not aimUtil.patchLookAt then
        return
    end
    self._penetrateUntil = os.clock() + 0.25
    if type(look) ~= "table" then
        look = {}
    elseif table.clone then
        look = table.clone(look)
    else
        local copy = {}
        for k, v in pairs(look) do
            copy[k] = v
        end
        look = copy
    end
    look = aimUtil.patchLookAt(cam, aimPos, look, self.app)
    return { look = look }
end

function Wallbang:_rayStep(orig, origin, direction, params, targetChar)
    local dir = direction
    local dist = dir.Magnitude
    if dist < 0.05 then
        return orig(origin, direction, params)
    end
    local unit = dir.Unit
    local pos = origin
    local left = dist
    local lpChar = self.app.localPlayer and self.app.localPlayer.Character
    for _ = 1, 14 do
        local hit = orig(pos, unit * left, params)
        if not hit then
            return nil
        end
        local inst = hit.Instance
        if inst and targetChar and inst:IsDescendantOf(targetChar) then
            return hit
        end
        if inst and lpChar and inst:IsDescendantOf(lpChar) then
            pos = hit.Position + unit * 0.06
        else
            local traveled = math.max((hit.Position - pos).Magnitude, 0.01)
            left -= traveled
            if left <= 0.15 then
                break
            end
            pos = hit.Position + unit * 0.1
        end
    end
    return nil
end

function Wallbang:_installRaycast()
    if self._rayRestore then
        return
    end
    local g = getgenv()
    g.AUDIT_ORIG = g.AUDIT_ORIG or {}
    local orig = g.AUDIT_ORIG.raycast
    if type(orig) ~= "function" then
        orig = workspace.Raycast
        g.AUDIT_ORIG.raycast = orig
    end
    local selfRef = self
    local function penetrating(origin, direction, params)
        if not selfRef:_penetrationActive() or not selfRef._targetChar then
            return orig(origin, direction, params)
        end
        local hit = selfRef:_rayStep(orig, origin, direction, params, selfRef._targetChar)
        if hit then
            return hit
        end
        return orig(origin, direction, params)
    end
    local pinOk = pcall(function()
        workspace.Raycast = penetrating
    end)
    if not pinOk then
        local hf = g.hookfunction
        if type(hf) == "function" then
            pcall(function()
                local old = hf(workspace.Raycast, penetrating)
                g.AUDIT_ORIG.raycastHook = old
            end)
        end
    end
    self._rayRestore = function()
        pcall(function()
            workspace.Raycast = orig
        end)
        self._rayRestore = nil
    end
end

function Wallbang:_uninstallRaycast()
    if self._rayRestore then
        pcall(self._rayRestore)
    end
end

function Wallbang:start()
    self:stop()
    if not self:_enabled() then
        return
    end
    local profile = self.app.placeProfile
    if profile and profile.ensureWeaponHooks then
        profile.ensureWeaponHooks()
    end
    if profile and profile.syncNetEventHook then
        profile.syncNetEventHook()
    end
    if profile and profile.addPredictModifier then
        self._predictConn = profile.addPredictModifier(function(ws, t, f1, look, f2)
            return self:_onPredict(ws, t, f1, look, f2)
        end)
    end
    local cfg = self:_cfg()
    if cfg and cfg.wallbangPenetrate ~= false then
        self:_installRaycast()
    end
end

function Wallbang:stop()
    self._targetChar = nil
    self._targetPos = nil
    self._penetrateUntil = 0
    self:_uninstallRaycast()
    local profile = self.app.placeProfile
    if profile and profile.syncNetEventHook then
        profile.syncNetEventHook()
    end
    if self._predictConn then
        pcall(function()
            self._predictConn:Disconnect()
        end)
        self._predictConn = nil
    end
end

return Wallbang