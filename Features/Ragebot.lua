--[[ Visible-only rage aim: server look / Fire payloads (no camera snap). ]]

local Ragebot = {}
Ragebot.__index = Ragebot

function Ragebot.new(app)
    return setmetatable({
        app = app,
        _predictConn = nil,
    }, Ragebot)
end

function Ragebot:_cfg()
    return self.app.config and self.app.config.aim
end

function Ragebot:_enabled()
    local cfg = self:_cfg()
    return cfg and cfg.ragebot == true
end

function Ragebot:_shotOrigin(cam)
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

function Ragebot:pickTarget()
    if not self:_enabled() then
        return nil, nil
    end
    local ts = self.app.targetSelect
    if not ts or not ts.pickBest then
        return nil, nil
    end
    local cfg = self:_cfg()
    return ts.pickBest(self.app, {
        fovDeg = cfg.ragebotFov or 110,
        visibleOnly = true,
        aimPart = cfg.aimPart,
    })
end

function Ragebot:buildFireContext(targetPos)
    if typeof(targetPos) ~= "Vector3" then
        return nil
    end
    local cam = workspace.CurrentCamera
    local origin = self:_shotOrigin(cam)
    if typeof(origin) ~= "Vector3" then
        return nil
    end
    local delta = targetPos - origin
    if delta.Magnitude < 0.05 then
        return nil
    end
    local dir = delta.Unit
    return {
        hitPos = targetPos,
        origin = origin,
        direction = dir,
        player = nil,
        hit = { Position = targetPos, Normal = -dir },
    }
end

function Ragebot:storePending(ctx)
    local profile = self.app.placeProfile
    if profile then
        profile._pendingRagebot = ctx
    end
end

function Ragebot:prepareServerFire(payload)
    if not self:_enabled() or type(payload) ~= "table" then
        return payload
    end
    local _, pos = self:pickTarget()
    local ctx = pos and self:buildFireContext(pos) or nil
    self:storePending(ctx)
    if not ctx then
        return payload
    end
    local patcher = self.app.wallbangFire
    if patcher and patcher.apply then
        return patcher.apply(payload, ctx)
    end
    return payload
end

function Ragebot:_onPredict(_ws, _t, _f1, look, _f2)
    if not self:_enabled() then
        return
    end
    local profile = self.app.placeProfile
    if profile and profile._pendingWallbang and profile._pendingWallbang.hitPos then
        return
    end
    local _, targetPos = self:pickTarget()
    if not targetPos then
        self:storePending(nil)
        return
    end
    local ctx = self:buildFireContext(targetPos)
    self:storePending(ctx)
    local cam = workspace.CurrentCamera
    local aimUtil = self.app.aimUtil
    if not cam or not aimUtil or not aimUtil.patchLookAt then
        return
    end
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
    look = aimUtil.patchLookAt(cam, targetPos, look, self.app)
    return { look = look }
end

function Ragebot:start()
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
end

function Ragebot:stop()
    local profile = self.app.placeProfile
    if profile then
        profile._pendingRagebot = nil
        if profile.syncNetEventHook then
            profile.syncNetEventHook()
        end
    end
    if self._predictConn then
        pcall(function()
            self._predictConn:Disconnect()
        end)
        self._predictConn = nil
    end
end

return Ragebot