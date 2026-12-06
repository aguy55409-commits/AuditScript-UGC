local TracerAudit = {}
TracerAudit.__index = TracerAudit

function TracerAudit.new(app)
    return setmetatable({
        app = app,
        _shotConn = nil,
        _netConn = nil,
        _folder = nil,
        _lastAt = 0,
    }, TracerAudit)
end

function TracerAudit:_ensureFolder()
    local cam = workspace.CurrentCamera
    local parent = cam or workspace
    if self._folder and self._folder.Parent == parent then
        return self._folder
    end
    if self._folder then
        pcall(function()
            self._folder:Destroy()
        end)
    end
    local f = Instance.new("Folder")
    f.Name = "AuditTracers"
    f.Parent = parent
    self._folder = f
    return f
end

function TracerAudit:_shotOrigin()
    local util = self.app.viewmodelUtil
    if util and util.muzzlePosition then
        local pos = util.muzzlePosition(workspace.CurrentCamera)
        if typeof(pos) == "Vector3" then
            return pos
        end
    end
    local cam = workspace.CurrentCamera
    return cam and cam.CFrame.Position or Vector3.zero
end

function TracerAudit:_shouldDraw()
    local now = os.clock()
    if now - self._lastAt < 0.02 then
        return false
    end
    self._lastAt = now
    return true
end

function TracerAudit:_spawnPart(origin, endPos, color, duration, thickness)
    local dist = (endPos - origin).Magnitude
    if dist < 0.5 then
        return
    end
    local folder = self:_ensureFolder()
    local mid = origin + (endPos - origin) * 0.5
    local part = Instance.new("Part")
    part.Name = "Tracer"
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Material = Enum.Material.Neon
    part.Color = color
    part.Size = Vector3.new(thickness, thickness, dist)
    part.CFrame = CFrame.lookAt(mid, endPos)
    part.Transparency = 0
    part.Parent = folder
    game:GetService("Debris"):AddItem(part, duration)
end

function TracerAudit:drawTracer(origin, direction)
    local cfg = self.app.config.tracers
    if not cfg or not cfg.enabled then
        return
    end
    if not self:_shouldDraw() then
        return
    end
    if typeof(direction) ~= "Vector3" then
        return
    end
    if typeof(origin) ~= "Vector3" then
        origin = self:_shotOrigin()
    end
    local dir = direction.Magnitude > 1e-4 and direction.Unit or nil
    local cam = workspace.CurrentCamera
    if not dir and cam then
        dir = cam.CFrame.LookVector
    end
    if not dir then
        return
    end
    local length = cfg.length or 600
    local duration = cfg.duration or 0.45
    local color = cfg.color or Color3.fromRGB(255, 220, 80)
    local thickness = math.clamp(cfg.thickness or 0.25, 0.12, 0.9)
    local endPos = origin + dir * length

    self:_spawnPart(origin, endPos, color, duration, thickness)

    if Drawing and Drawing.new and cam then
        local function w2s(v)
            local p, on = cam:WorldToViewportPoint(v)
            return Vector2.new(p.X, p.Y), on and p.Z > 0
        end
        local a, oa = w2s(origin)
        local b, ob = w2s(endPos)
        if oa or ob then
            local ln = Drawing.new("Line")
            ln.From = a
            ln.To = b
            ln.Thickness = math.clamp((cfg.lineThickness or 3), 1, 8)
            ln.Color = color
            ln.Visible = true
            task.delay(duration, function()
                pcall(function()
                    ln:Remove()
                end)
            end)
        end
    end
end

function TracerAudit:_onVectors(origin, direction)
    if direction then
        self:drawTracer(origin, direction)
    end
end

function TracerAudit:_onFire(netId, ...)
    local profile = self.app.placeProfile
    if not profile then
        return
    end
    local fireId = profile.fireNetId and profile.fireNetId()
    local fxId = profile.shotFxNetId and profile.shotFxNetId()
    local eq = profile.netIdEqual or function(a, b)
        return tostring(a) == tostring(b)
    end
    if not eq(netId, fireId) and not eq(netId, fxId) then
        return
    end
    local origin, direction
    if profile.vectorsFromFireArgs then
        origin, direction = profile.vectorsFromFireArgs(...)
    end
    self:_onVectors(origin, direction)
end

function TracerAudit:start()
    self:stop()
    self:_ensureFolder()
    local profile = self.app.placeProfile
    if profile.ensureWeaponHooks then
        profile.ensureWeaponHooks()
    end
    if profile.onShotFired then
        self._shotConn = profile.onShotFired(function(origin, direction)
            self:_onVectors(origin, direction)
        end)
    end
    if profile.addNetEventListener then
        self._netConn = profile.addNetEventListener(function(netId, ...)
            self:_onFire(netId, ...)
        end)
    end
end

function TracerAudit:stop()
    if self._shotConn then
        pcall(function()
            self._shotConn:Disconnect()
        end)
        self._shotConn = nil
    end
    if self._netConn then
        pcall(function()
            self._netConn:Disconnect()
        end)
        self._netConn = nil
    end
    if self._folder then
        pcall(function()
            self._folder:ClearAllChildren()
        end)
    end
end

return TracerAudit