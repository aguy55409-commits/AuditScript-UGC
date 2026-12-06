local Wallbang = {}
Wallbang.__index = Wallbang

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

function Wallbang.new(app)
    return setmetatable({
        app = app,
        _predictConn = nil,
        _rayRestore = nil,
        _targetChar = nil,
        _inShot = false,
    }, Wallbang)
end

function Wallbang:_cfg()
    return self.app.config and self.app.config.aim
end

function Wallbang:_enabled()
    local cfg = self:_cfg()
    return cfg and cfg.wallbang == true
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
        return nil, nil
    end
    local lp = self.app.localPlayer
    local cam = workspace.CurrentCamera
    if not cam or not lp or not lp.Character then
        return nil, nil
    end
    local fovRad = math.rad(math.clamp(cfg.wallbangFov or 90, 15, 360))
    local look = cam.CFrame.LookVector
    local origin = cam.CFrame.Position
    local wallOnly = cfg.wallbangOnly == true
    local bestPos, bestAng = nil, math.huge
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
                            self._targetChar = plr.Character
                        end
                    elseif ang < bestAng then
                        bestAng = ang
                        bestPos = pos
                        self._targetChar = plr.Character
                    end
                end
            end
        end
    end
    if not bestPos then
        self._targetChar = nil
    end
    return bestPos, self._targetChar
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
    self._inShot = true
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
    task.defer(function()
        self._inShot = false
        self._targetChar = nil
    end)
    return { look = look }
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
    workspace.Raycast = function(origin, direction, params)
        if not selfRef:_enabled() or not selfRef._inShot or not selfRef._targetChar then
            return orig(origin, direction, params)
        end
        local targetChar = selfRef._targetChar
        local dir = direction
        local dist = dir.Magnitude
        if dist < 0.05 then
            return orig(origin, direction, params)
        end
        local unit = dir.Unit
        local pos = origin
        local left = dist
        for _ = 1, 6 do
            local hit = orig(pos, unit * left, params)
            if not hit then
                return nil
            end
            if hit.Instance and hit.Instance:IsDescendantOf(targetChar) then
                return hit
            end
            local traveled = (hit.Position - pos).Magnitude
            left -= traveled
            if left <= 0.2 then
                break
            end
            pos = hit.Position + unit * 0.08
        end
        return orig(origin, direction, params)
    end
    self._rayRestore = function()
        workspace.Raycast = orig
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
    self._inShot = false
    self:_uninstallRaycast()
    if self._predictConn then
        pcall(function()
            self._predictConn:Disconnect()
        end)
        self._predictConn = nil
    end
end

return Wallbang