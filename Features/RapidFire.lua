local RapidFire = {}
RapidFire.__index = RapidFire

function RapidFire.new(app)
    return setmetatable({
        app = app,
        _hb = nil,
        _predictMod = nil,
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

function RapidFire:_zeroGun(ws)
    local frHook = self:_fireHook()
    if ws and frHook and frHook.zeroWeaponFireTimers then
        frHook.zeroWeaponFireTimers(ws)
    end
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
    local selfRef = self
    if profile and profile.addPredictModifier then
        self._predictMod = profile.addPredictModifier(function(ws)
            if not selfRef:_enabled() then
                return
            end
            local weaponEquip = selfRef.app.weaponEquip
            if weaponEquip and weaponEquip.isGunEquippedState and weaponEquip.isGunEquippedState(ws) then
                selfRef:_zeroGun(ws)
            end
        end)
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
        if not selfRef:_enabled() then
            return
        end
        if UIS and UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            selfRef:_zeroGun(selfRef:_gunState())
        end
    end)
end

function RapidFire:stop()
    if self._predictMod then
        pcall(function()
            self._predictMod:Disconnect()
        end)
        self._predictMod = nil
    end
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