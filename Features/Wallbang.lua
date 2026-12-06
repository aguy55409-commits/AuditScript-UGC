local Wallbang = {}
Wallbang.__index = Wallbang

function Wallbang.new(app)
    return setmetatable({
        app = app,
        _predictConn = nil,
        _pierce = nil,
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
            warn("[Audit] Wallbang: could not hook Raycast — try an executor with hookmetamethod")
        end
    end
    local profile = self.app.placeProfile
    if profile and profile.ensureWeaponHooks then
        profile.ensureWeaponHooks()
    end
    if profile and profile.addPredictModifier then
        self._predictConn = profile.addPredictModifier(function()
            self:_setPenetrate(true)
            task.delay(0.4, function()
                if self:_enabled() then
                    self:_setPenetrate(false)
                end
            end)
        end)
    end
    self:_setPenetrate(false)
end

function Wallbang:stop()
    self:_setPenetrate(false)
    local pierce = self:_pierceModule()
    if pierce and pierce.release then
        pierce.release()
    end
    if self._predictConn then
        pcall(function()
            self._predictConn:Disconnect()
        end)
        self._predictConn = nil
    end
end

return Wallbang