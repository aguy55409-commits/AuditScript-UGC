local NoSpread = {}
NoSpread.__index = NoSpread

function NoSpread.new(app)
    return setmetatable({
        app = app,
        _hb = nil,
    }, NoSpread)
end

function NoSpread:start()
    local profile = self.app.placeProfile
    if profile and profile.ensureWeaponHooks then
        profile.ensureWeaponHooks()
    end
    if profile and profile.syncNetEventHook then
        profile.syncNetEventHook()
    end
    local spread = self.app.spreadUtil
    if spread and spread.ensureWeaponStatsHooks then
        spread.ensureWeaponStatsHooks(self.app)
    end
    if self._hb then
        self._hb:Disconnect()
    end
    self._hb = self.app.services.RunService.Heartbeat:Connect(function()
        local cfg = self.app.config.aim
        if not cfg or not cfg.noSpread then
            return
        end
        if spread and spread.maintainBloom and profile then
            spread.maintainBloom(profile)
        end
    end)
end

function NoSpread:stop()
    if self._hb then
        self._hb:Disconnect()
        self._hb = nil
    end
    local spread = self.app.spreadUtil
    if spread and spread.releaseWeaponStatsHooks then
        spread.releaseWeaponStatsHooks()
    end
    local profile = self.app.placeProfile
    if profile and profile.syncNetEventHook then
        profile.syncNetEventHook()
    end
end

return NoSpread