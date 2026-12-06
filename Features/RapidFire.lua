local RapidFire = {}
RapidFire.__index = RapidFire

function RapidFire.new(app)
    return setmetatable({
        app = app,
        _hb = nil,
        _input = nil,
        _lastMacroShot = 0,
    }, RapidFire)
end

function RapidFire:_cfg()
    return self.app.config and self.app.config.aim
end

function RapidFire:_enabled()
    local cfg = self:_cfg()
    return cfg and cfg.rapidFire == true
end

function RapidFire:_interval()
    local cfg = self:_cfg()
    local rate = math.clamp(cfg and cfg.rapidFireRate or 22, 4, 60)
    return 1 / rate
end

function RapidFire:_fireHook()
    return self.app.fireRateHook
end

function RapidFire:_macroShot()
    local cfg = self:_cfg()
    if cfg and cfg.rapidFireMacro == false then
        return
    end
    local profile = self.app.placeProfile
    if not profile or not profile.invokePredictShot then
        return
    end
    profile.invokePredictShot()
end

function RapidFire:start()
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
    local hook = self:_fireHook()
    if hook and hook.install then
        hook.install({
            placeProfile = profile,
            hookUtil = self.app.hookUtil,
        })
    end
    local UIS = self.app.services.UserInputService
    self._lastMacroShot = 0
    self._hb = self.app.services.RunService.Heartbeat:Connect(function()
        if not self:_enabled() then
            return
        end
        local ws = profile and profile.getWeaponState and profile.getWeaponState()
        local frHook = self:_fireHook()
        if ws and frHook and frHook.zeroWeaponFireTimers then
            frHook.zeroWeaponFireTimers(ws)
        end
        if not UIS or not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            return
        end
        local now = os.clock()
        if now - self._lastMacroShot < self:_interval() then
            return
        end
        self._lastMacroShot = now
        self:_macroShot()
    end)
end

function RapidFire:stop()
    if self._hb then
        self._hb:Disconnect()
        self._hb = nil
    end
    local hook = self:_fireHook()
    if hook and hook.release then
        hook.release()
    end
end

return RapidFire