local SilentAim = {}
SilentAim.__index = SilentAim

function SilentAim.new(app)
    return setmetatable({
        app = app,
        _predictConn = nil,
        _lastTargetPos = nil,
    }, SilentAim)
end

function SilentAim:_cfg()
    return self.app.config and self.app.config.aim
end

function SilentAim:_enabled()
    local cfg = self:_cfg()
    return cfg and cfg.silentAim == true
end

function SilentAim:_shotOrigin(cam)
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

function SilentAim:pickTarget()
    if not self:_enabled() then
        return nil, nil
    end
    local ts = self.app.targetSelect
    if not ts or not ts.pickBest then
        return nil, nil
    end
    local cfg = self:_cfg()
    local cache = self.app.aimTargetCache
    local opts = {
        fovDeg = cfg.silentAimFov or cfg.aimbotFov or 90,
        visibleOnly = cfg.silentVisibleOnly,
        aimPart = cfg.aimPart,
    }
    if cache and cache.pick then
        return cache.pick(self.app, opts)
    end
    return ts.pickBest(self.app, opts)
end

function SilentAim:buildFireContext(targetPos)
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

function SilentAim:storePending(ctx)
    local profile = self.app.placeProfile
    if profile then
        profile._pendingSilentAim = ctx
    end
end

function SilentAim:prepareServerFire(payload)
    if not self:_enabled() or type(payload) ~= "table" then
        return payload
    end
    local profile = self.app.placeProfile
    local cfg = self:_cfg()
    if cfg and cfg.wallbang then
        local wctx = profile and profile._pendingWallbang
        if wctx and wctx.hit then
            return payload
        end
    end
    local cache = self.app.aimTargetCache
    if cache and cache.clear then
        cache.clear()
    end
    local _, pos = self:pickTarget()
    local ctx = pos and self:buildFireContext(pos) or nil
    self:storePending(ctx)
    if not ctx then
        return payload
    end
    if cfg and cfg.wallbang then
        local patcher = self.app.wallbangFire
        if patcher and patcher.apply then
            return patcher.apply(payload, ctx)
        end
    else
        local patch = self.app.fireAimPatch
        if patch and patch.applyToPayload then
            patch.applyToPayload(payload, pos, ctx.origin)
        end
    end
    return payload
end

function SilentAim:_onPredict(_ws, _t, _f1, look, _f2)
    if not self:_enabled() then
        return
    end
    local profile = self.app.placeProfile
    if profile and profile._pendingWallbang and profile._pendingWallbang.hitPos then
        return
    end
    local _, targetPos = self:pickTarget()
    self._lastTargetPos = targetPos
    if not targetPos then
        self:storePending(nil)
        return
    end
    local ctx = self:buildFireContext(targetPos)
    self:storePending(ctx)
end

function SilentAim:start()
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

function SilentAim:stop()
    local profile = self.app.placeProfile
    if profile then
        profile._pendingSilentAim = nil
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
    self._lastTargetPos = nil
end

return SilentAim