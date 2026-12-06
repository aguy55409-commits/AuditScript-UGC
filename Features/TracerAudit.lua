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
    f.Parent = workspace.CurrentCamera or workspace
    self._folder = f
    return f
end

function TracerAudit:_shouldDraw()
    local now = os.clock()
    if now - self._lastAt < 0.035 then
        return false
    end
    self._lastAt = now
    return true
end

function TracerAudit:_vectorsFromPayload(payload)
    if type(payload) ~= "table" then
        return nil, nil
    end
    local cam = workspace.CurrentCamera
    local origin = payload.origin
    local direction = payload.direction or payload.dir
    if typeof(origin) ~= "Vector3" and cam then
        origin = cam.CFrame.Position
    end
    if typeof(direction) ~= "Vector3" then
        if type(payload.x) == "number" then
            direction = Vector3.new(payload.x, payload.y or 0, payload.z or 0)
        elseif cam then
            direction = cam.CFrame.LookVector
        end
    end
    if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" then
        return origin, direction
    end
    return nil, nil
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
    local cam = workspace.CurrentCamera
    if not cam then
        return
    end
    local length = cfg.length or 450
    local duration = cfg.duration or 0.35
    local color = cfg.color or Color3.fromRGB(255, 220, 80)
    local thickness = cfg.thickness or 0.08
    local endPos = origin + direction.Unit * length

    if Drawing and Drawing.new then
        local function w2s(v)
            local p, on = cam:WorldToViewportPoint(v)
            return Vector2.new(p.X, p.Y), on and p.Z > 0
        end
        local a, oa = w2s(origin)
        local b, ob = w2s(endPos)
        if oa and ob then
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
            return
        end
    end

    local folder = self:_ensureFolder()
    local dist = (endPos - origin).Magnitude
    if dist < 1 then
        return
    end
    local mid = origin + direction.Unit * (dist * 0.5)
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
    part.Transparency = 0.15
    part.Parent = folder
    local debris = game:GetService("Debris")
    debris:AddItem(part, duration)
end

function TracerAudit:_onVectors(origin, direction)
    if origin and direction then
        self:drawTracer(origin, direction)
    end
end

function TracerAudit:_onFire(netId, ...)
    local profile = self.app.placeProfile
    if not profile or not profile.fireNetId then
        return
    end
    if netId ~= profile.fireNetId() then
        return
    end
    local payload = select(1, ...)
    local origin, direction = self:_vectorsFromPayload(payload)
    self:_onVectors(origin, direction)
end

function TracerAudit:start()
    self:stop()
    self:_ensureFolder()
    local profile = self.app.placeProfile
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