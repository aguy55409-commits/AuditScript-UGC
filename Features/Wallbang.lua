local WallbangFire = nil

local Wallbang = {}
Wallbang.__index = Wallbang

local function importWallbangFire()
    if WallbangFire then
        return WallbangFire
    end
    local g = getgenv()
    local audit = g.BetaAudit
    if audit and audit.wallbangFireModule then
        WallbangFire = audit.wallbangFireModule
        return WallbangFire
    end
    return nil
end

function Wallbang.new(app)
    return setmetatable({
        app = app,
        _predictConn = nil,
    }, Wallbang)
end

function Wallbang:_cfg()
    return self.app.config and self.app.config.aim
end

function Wallbang:_enabled()
    local cfg = self:_cfg()
    return cfg and cfg.wallbang == true
end

function Wallbang:_pierceModule()
    return self.app.pierceRaycast
end

function Wallbang:_setPenetrate(on)
    local pierce = self:_pierceModule()
    if pierce and pierce.setActive then
        pierce.setActive(on)
    end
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

function Wallbang:computePierceContext()
    if not self:_enabled() then
        return nil
    end
    local lp = self.app.localPlayer
    local cam = workspace.CurrentCamera
    if not cam or not lp or not lp.Character then
        return nil
    end
    local origin = self:_shotOrigin(cam)
    if typeof(origin) ~= "Vector3" then
        return nil
    end
    local maxRange = 1400
    local direction = cam.CFrame.LookVector * maxRange
    local pierce = self:_pierceModule()
    if not pierce or not pierce.castPierce then
        return nil
    end
    local hit = pierce.castPierce(origin, direction, maxRange, lp.Character)
    if not hit or not hit.Instance then
        return nil
    end
    local model = hit.Instance:FindFirstAncestorOfClass("Model")
    if not model then
        return nil
    end
    local hum = model:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then
        return nil
    end
    local enemyPlr = self.app.services.Players:GetPlayerFromCharacter(model)
    if enemyPlr and enemyPlr ~= lp and self.app.team and self.app.team.isEnemy then
        if not self.app.team:isEnemy(enemyPlr) then
            return nil
        end
    elseif enemyPlr == lp then
        return nil
    end
    local hitPos = hit.Position
    local dir = (hitPos - origin).Unit
    return {
        hit = hit,
        hitPos = hitPos,
        character = model,
        player = enemyPlr,
        origin = origin,
        direction = dir,
    }
end

function Wallbang:_storePending(ctx)
    local profile = self.app.placeProfile
    if profile then
        profile._pendingWallbang = ctx
    end
end

function Wallbang:prepareServerFire(payload)
    if not self:_enabled() or type(payload) ~= "table" then
        return payload
    end
    local profile = self.app.placeProfile
    local ctx = profile and profile._pendingWallbang
    if not ctx or not ctx.hit then
        ctx = self:computePierceContext()
        self:_storePending(ctx)
    end
    if not ctx or not ctx.hit then
        return payload
    end
    local patcher = self.app.wallbangFire or importWallbangFire()
    if not patcher or not patcher.apply then
        return payload
    end
    return patcher.apply(payload, ctx)
end

function Wallbang:_onPredict(_ws, _t, _f1, look, _f2)
    if not self:_enabled() then
        return
    end
    self:_setPenetrate(true)
    local ctx = self:computePierceContext()
    self:_storePending(ctx)
    if not ctx or not ctx.hitPos then
        return
    end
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
    look = aimUtil.patchLookAt(cam, ctx.hitPos, look, self.app)
    return { look = look }
end

function Wallbang:start()
    self:stop()
    if not self:_enabled() then
        return
    end
    local pierce = self:_pierceModule()
    if pierce and pierce.install then
        local ok = pierce.install()
        if not ok and not Wallbang._installWarned then
            Wallbang._installWarned = true
            warn("[Audit] Wallbang: client Raycast hook failed; server Fire patch still active")
        end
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
    self:_setPenetrate(false)
end

function Wallbang:stop()
    self:_setPenetrate(false)
    local profile = self.app.placeProfile
    if profile then
        profile._pendingWallbang = nil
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

return Wallbang