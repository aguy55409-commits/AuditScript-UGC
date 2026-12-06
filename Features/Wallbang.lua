local Wallbang = {}
Wallbang.__index = Wallbang

local MAX_PIERCE = 18

function Wallbang.new(app)
    return setmetatable({
        app = app,
        _predictConn = nil,
        _rayRestore = nil,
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
        return true
    end
    return os.clock() < self._penetrateUntil
end

function Wallbang:_markShotWindow()
    self._penetrateUntil = os.clock() + 0.35
end

local function humanoidRoot(hit)
    local inst = hit and hit.Instance
    if not inst then
        return nil
    end
    local model = inst:FindFirstAncestorOfClass("Model")
    if not model then
        return nil
    end
    local hum = model:FindFirstChildOfClass("Humanoid")
    if hum and hum.Health > 0 then
        return model
    end
    return nil
end

function Wallbang:_pierceRay(orig, origin, direction, params)
    local dir = direction
    local dist = dir.Magnitude
    if dist < 0.05 then
        return orig(origin, direction, params)
    end
    local unit = dir.Unit
    local pos = origin
    local left = dist
    local lpChar = self.app.localPlayer and self.app.localPlayer.Character
    for _ = 1, MAX_PIERCE do
        local hit = orig(pos, unit * left, params)
        if not hit then
            return nil
        end
        local inst = hit.Instance
        local char = humanoidRoot(hit)
        if char then
            if lpChar and char == lpChar then
                pos = hit.Position + unit * 0.06
            else
                return hit
            end
        elseif inst and lpChar and inst:IsDescendantOf(lpChar) then
            pos = hit.Position + unit * 0.06
        else
            local traveled = math.max((hit.Position - pos).Magnitude, 0.01)
            left -= traveled
            if left <= 0.12 then
                return hit
            end
            pos = hit.Position + unit * 0.12
        end
    end
    return orig(origin, direction, params)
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
        if not selfRef:_penetrationActive() then
            return orig(origin, direction, params)
        end
        return selfRef:_pierceRay(orig, origin, direction, params)
    end
    local pinOk = pcall(function()
        workspace.Raycast = penetrating
    end)
    if not pinOk then
        local hf = g.hookfunction
        if type(hf) == "function" then
            pcall(function()
                g.AUDIT_ORIG.raycastHook = hf(workspace.Raycast, penetrating)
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
    if profile and profile.addPredictModifier then
        self._predictConn = profile.addPredictModifier(function()
            self:_markShotWindow()
        end)
    end
    self:_installRaycast()
end

function Wallbang:stop()
    self._penetrateUntil = 0
    self:_uninstallRaycast()
    if self._predictConn then
        pcall(function()
            self._predictConn:Disconnect()
        end)
        self._predictConn = nil
    end
end

return Wallbang