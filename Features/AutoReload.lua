local AutoReload = {}
AutoReload.__index = AutoReload

function AutoReload.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
        _lastTry = 0,
    }, AutoReload)
end

function AutoReload:_cfg()
    return self.app.config.aim
end

function AutoReload:_enabled()
    local cfg = self:_cfg()
    return cfg and cfg.autoReload == true
end

function AutoReload:_tick()
    if not self:_enabled() then
        return
    end
    local profile = self.app.placeProfile
    if not profile or not profile.getWeaponState then
        return
    end
    local ws = profile.getWeaponState()
    if not ws then
        return
    end
    local mods = profile.gameModules and profile.gameModules()
    if not mods or not mods.ClientWeaponState then
        return
    end
    local CWS = mods.ClientWeaponState
    local equipped = CWS.equipped and CWS.equipped(ws)
    if not equipped or type(equipped.magazine) ~= "number" then
        return
    end
    if equipped.magazine > 0 then
        return
    end
    local now = workspace:GetServerTimeNow()
    if CWS.canReload and not CWS.canReload(ws, now) then
        return
    end
    local clock = os.clock()
    if clock - self._lastTry < 0.35 then
        return
    end
    self._lastTry = clock
    if profile.requestReload then
        pcall(profile.requestReload)
    end
end

function AutoReload:start()
    self:stop()
    if not self:_enabled() then
        return
    end
    local profile = self.app.placeProfile
    if profile and profile.ensureWeaponHooks then
        profile.ensureWeaponHooks()
    end
    self._conn = self.app.services.RunService.Heartbeat:Connect(function()
        self:_tick()
    end)
end

function AutoReload:stop()
    if self._conn then
        self._conn:Disconnect()
        self._conn = nil
    end
end

return AutoReload