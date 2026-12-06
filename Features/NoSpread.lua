local NoSpread = {}
NoSpread.__index = NoSpread

function NoSpread.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
    }, NoSpread)
end

function NoSpread:start()
    self:stop()
    local profile = self.app.placeProfile
    if profile.ensureWeaponHooks then
        profile.ensureWeaponHooks()
    end
    local SpreadUtil = self.app.spreadUtil
    self._conn = self.app.services.RunService.Heartbeat:Connect(function()
        if not SpreadUtil or not SpreadUtil.configOn() then
            return
        end
        SpreadUtil.scanWeaponStates()
        local profile = self.app.placeProfile
        if profile.getWeaponState then
            local ws = profile.getWeaponState()
            SpreadUtil.maintainWeaponState(ws)
        end
    end)
end

function NoSpread:stop()
    if self._conn then
        self._conn:Disconnect()
        self._conn = nil
    end
end

return NoSpread