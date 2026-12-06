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
end

function NoSpread:stop()
end

return NoSpread