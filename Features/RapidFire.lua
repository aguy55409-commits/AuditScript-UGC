local RapidFire = {}
RapidFire.__index = RapidFire

function RapidFire.new(app)
    return setmetatable({
        app = app,
        _hb = nil,
    }, RapidFire)
end

function RapidFire:_cfg()
    return self.app.config and self.app.config.aim
end

function RapidFire:_enabled()
    local cfg = self:_cfg()
    return cfg and cfg.rapidFire == true
end

function RapidFire:_fireHook()
    return self.app.fireRateHook
end

function RapidFire:_gunState()
    local profile = self.app.placeProfile
    local we = self.app.weaponEquip
    if not profile or not we then
        return nil
    end
    local ws = profile._lastWeaponState or (profile.getWeaponState and profile.getWeaponState())
    if ws and we.isGunEquippedState(ws) then
        return ws
    end
    return nil
end

function RapidFire:_aiming()
    local UIS = self.app.services.UserInputService
    return UIS and UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
end

function RapidFire:start()
    self:stop()
    if not self:_enabled() then
        return
    end
    local we = self.app.weaponEquip
    if we and we.warm then
        we.warm()
    end
    local profile = self.app.placeProfile
    local pacing = self.app.firePacing
    if pacing and pacing.reset then
        pacing.reset()
    end
    if profile and profile.ensureWeaponHooks then
        profile.ensureWeaponHooks()
    end
    local cr = self.app.combatRemotes
    if cr and cr.sync then
        pcall(cr.sync)
    end
    local hook = self:_fireHook()
    if hook and hook.install then
        hook.install({
            placeProfile = profile,
            hookUtil = self.app.hookUtil,
            weaponEquip = we,
        })
    end
    local UIS = self.app.services.UserInputService
    self._hb = self.app.services.RunService.Heartbeat:Connect(function()
        if not self:_enabled() then
            return
        end
        if not UIS or not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            return
        end
        local ws = self:_gunState()
        if not ws then
            return
        end
        local pacingNow = self.app.firePacing
        local ads = self:_aiming()
        if pacingNow and pacingNow.readyToEmit and not pacingNow.readyToEmit(ws, ads) then
            return
        end
        local frHook = self:_fireHook()
        if frHook and frHook.zeroWeaponFireTimers then
            frHook.zeroWeaponFireTimers(ws)
        end
        if profile and profile.emitClientFire then
            pcall(profile.emitClientFire, {})
        end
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
    local pacing = self.app.firePacing
    if pacing and pacing.reset then
        pacing.reset()
    end
    local cr = self.app.combatRemotes
    if cr and cr.sync then
        pcall(cr.sync)
    end
end

return RapidFire