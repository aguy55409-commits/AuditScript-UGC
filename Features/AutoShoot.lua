--[[ Auto fire when silent-aim / FOV has a valid enemy (virtual LMB). ]]

local AutoShoot = {}
AutoShoot.__index = AutoShoot

function AutoShoot.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
        _holding = false,
    }, AutoShoot)
end

function AutoShoot:_cfg()
    return self.app.config and self.app.config.aim
end

function AutoShoot:_enabled()
    local cfg = self:_cfg()
    return cfg and cfg.autoShoot == true
end

function AutoShoot:_hasAmmo()
    local profile = self.app.placeProfile
    if not profile or not profile.getWeaponState then
        return true
    end
    local ws = profile.getWeaponState()
    if not ws then
        return true
    end
    local mods = profile.gameModules and profile.gameModules()
    local CWS = mods and mods.ClientWeaponState
    if not CWS or not CWS.equipped then
        return true
    end
    local eq = CWS.equipped(ws)
    if not eq or type(eq.magazine) ~= "number" then
        return true
    end
    return eq.magazine > 0
end

function AutoShoot:_targetInFov()
    local sa = self.app.silentAim
    if sa and sa.pickTarget then
        local _, pos = sa:pickTarget()
        return typeof(pos) == "Vector3"
    end
    local ts = self.app.targetSelect
    local cfg = self:_cfg()
    if not ts or not ts.pickBest then
        return false
    end
    local _, pos = ts.pickBest(self.app, {
        fovDeg = cfg.autoShootFov or cfg.silentAimFov or 90,
        visibleOnly = cfg.autoShootVisibleOnly == true,
        useCameraRay = cfg.autoShootVisibleOnly == true,
        aimPart = cfg.aimPart,
        maxDistance = cfg.autoShootMaxDistance or 650,
        predictLeadMs = cfg.predictionLead and cfg.predictionMs or 0,
        priority = cfg.targetPriority,
    })
    return typeof(pos) == "Vector3"
end

function AutoShoot:_userHoldingFire()
    local UIS = self.app.services.UserInputService
    return UIS and UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
end

function AutoShoot:_release(vi)
    if self._holding and vi and vi.setMouseButton1 then
        vi.setMouseButton1(false)
    end
    self._holding = false
end

function AutoShoot:_tick()
    if not self:_enabled() then
        self:_release(self.app.virtualInput)
        return
    end
    local vi = self.app.virtualInput
    if not vi then
        return
    end
    local UIS = self.app.services.UserInputService
    if UIS and UIS:GetFocusedTextBox() then
        self:_release(vi)
        return
    end
    if not self:_hasAmmo() then
        self:_release(vi)
        return
    end
    local onTarget = self:_targetInFov()
    if onTarget and not self:_userHoldingFire() then
        if not self._holding and vi.setMouseButton1 and vi.setMouseButton1(true) then
            self._holding = true
        end
    else
        self:_release(vi)
    end
end

function AutoShoot:start()
    self:stop()
    if not self:_enabled() then
        return
    end
    local profile = self.app.placeProfile
    if profile and profile.ensureWeaponHooks then
        profile.ensureWeaponHooks()
    end
    if profile and profile.syncNetEventHook then
        pcall(profile.syncNetEventHook)
    end
    local a = self:_cfg()
    if a and (a.silentAim or a.autoShoot) then
        pcall(function()
            if profile.ensureWeaponHooks then
                profile.ensureWeaponHooks()
            end
        end)
    end
    pcall(function()
        local cr = self.app.combatRemotes
        if cr and cr.sync then
            cr.sync()
        end
    end)
    self._conn = self.app.services.RunService.RenderStepped:Connect(function()
        self:_tick()
    end)
end

function AutoShoot:stop()
    self:_release(self.app.virtualInput)
    if self._conn then
        self._conn:Disconnect()
        self._conn = nil
    end
end

return AutoShoot