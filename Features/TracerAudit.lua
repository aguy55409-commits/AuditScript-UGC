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
    if self._folder and self._folder.Parent then
        return self._folder
    end
    local f = Instance.new("Folder")
    f.Name = "AuditTracers"
    f.Parent = workspace
    self._folder = f
    return f
end

function TracerAudit:_shouldDraw()
    local now = os.clock()
    if now - self._lastAt < 0.03 then
        return false
    end
    self._lastAt = now
    return true
end

function TracerAudit:_spawnBeam(origin, endPos, color, duration, width)
    local dist = (endPos - origin).Magnitude
    if dist < 0.5 then
        return
    end
    local folder = self:_ensureFolder()
    local host = Instance.new("Part")
    host.Name = "TracerHost"
    host.Anchored = true
    host.CanCollide = false
    host.CanQuery = false
    host.CanTouch = false
    host.Transparency = 1
    host.Size = Vector3.new(0.2, 0.2, 0.2)
    host.CFrame = CFrame.new(origin)
    host.Parent = folder

    local a0 = Instance.new("Attachment")
    a0.Position = Vector3.zero
    a0.Parent = host
    local a1 = Instance.new("Attachment")
    a1.Position = host.CFrame:PointToObjectSpace(endPos)
    a1.Parent = host

    local beam = Instance.new("Beam")
    beam.Attachment0 = a0
    beam.Attachment1 = a1
    beam.Color = ColorSequence.new(color)
    beam.LightEmission = 1
    beam.LightInfluence = 0
    beam.FaceCamera = true
    beam.Width0 = width
    beam.Width1 = width
    beam.Transparency = NumberSequence.new(0.1)
    beam.Parent = host

    game:GetService("Debris"):AddItem(host, duration)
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
    part.Transparency = 0.05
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
    if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
        return
    end
    local dir = direction.Magnitude > 1e-4 and direction.Unit or Vector3.new(0, 0, -1)
    local length = cfg.length or 450
    local duration = cfg.duration or 0.4
    local color = cfg.color or Color3.fromRGB(255, 220, 80)
    local width = math.clamp((cfg.thickness or 0.15) * 4, 0.12, 1.2)
    local thickness = math.clamp(cfg.thickness or 0.15, 0.06, 0.5)
    local endPos = origin + dir * length

    self:_spawnBeam(origin, endPos, color, duration, width)
    self:_spawnPart(origin, endPos, color, duration * 0.85, thickness)

    if Drawing and Drawing.new then
        local cam = workspace.CurrentCamera
        if cam then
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
                ln.Thickness = math.clamp((cfg.lineThickness or 2), 1, 6)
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
end

function TracerAudit:_onVectors(origin, direction)
    if origin and direction then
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
    local eq = profile.netIdEqual
    if not eq then
        eq = function(a, b)
            return tostring(a) == tostring(b)
        end
    end
    if not eq(netId, fireId) and not eq(netId, fxId) then
        return
    end
    local origin, direction
    if profile.vectorsFromFireArgs then
        origin, direction = profile.vectorsFromFireArgs(...)
    elseif profile.vectorsFromShotPayload then
        origin, direction = profile.vectorsFromShotPayload(select(1, ...))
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
    if profile._installNetHooks then
        profile._installNetHooks()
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