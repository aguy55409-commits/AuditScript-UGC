local NoSpread = {}
NoSpread.__index = NoSpread

function NoSpread.new(app)
    return setmetatable({ app = app }, NoSpread)
end

function NoSpread:start()
    local profile = self.app.placeProfile
    if profile and profile.ensureWeaponHooks then
        profile.ensureWeaponHooks()
    end
    local spread = self.app.spreadUtil
    if spread and spread.ensureWeaponStatsHooks then
        spread.ensureWeaponStatsHooks(self.app)
    end
end

function NoSpread:stop()
    local spread = self.app.spreadUtil
    if spread and spread.releaseWeaponStatsHooks then
        spread.releaseWeaponStatsHooks()
    end
end

return NoSpread