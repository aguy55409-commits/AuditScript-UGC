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

function SilentAim:_firePatchActive()
    local cfg = self:_cfg()
    if not cfg then
        return false
    end
    return cfg.silentAim == true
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
    local bt = self.app.backtrack
    if bt and bt:enabled() and bt:crosshairOnLagTarget and bt:crosshairOnLagTarget() then
        local pos = bt.pickFireAimPos and bt:pickFireAimPos()
        if typeof(pos) == "Vector3" then
            return nil, pos
        end
    end
    if not self:_firePatchActive() then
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
        visibleOnly = cfg.silentVisibleOnly == true,
        useCameraRay = cfg.silentVisibleOnly == true,
        aimPart = cfg.aimPart,
        predictLeadMs = cfg.predictionLead and cfg.predictionMs or 0,
        priority = cfg.targetPriority,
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
    if not self:_firePatchActive() or type(payload) ~= "table" then
        return payload
    end
    local _, pos = self:pickTarget()
    if not pos and typeof(self._lastTargetPos) == "Vector3" then
        pos = self._lastTargetPos
    end
    local ctx = pos and self:buildFireContext(pos) or nil
    self:storePending(ctx)
    if not pos then
        return payload
    end
    local patch = self.app.fireAimPatch
    local fallback = patch and patch.payloadOrigin and patch.payloadOrigin(payload, self:_shotOrigin())
    if patch and patch.applyToPayload then
        patch.applyToPayload(payload, pos, fallback)
    end
    return payload
end

function SilentAim:_onPredict(_ws, _t, _f1, look, _f2)
    if not self:_firePatchActive() then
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
    if not self:_firePatchActive() then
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