local BulletTracers = {}
BulletTracers.__index = BulletTracers

function BulletTracers.new(app)
    return setmetatable({
        app = app,
        _conns = {},
        _folder = nil,
        _lastDraw = 0,
    }, BulletTracers)
end

function BulletTracers:_cfg()
    return self.app.config and self.app.config.visual
end

function BulletTracers:_enabled()
    local cfg = self:_cfg()
    return cfg and cfg.bulletTracers == true
end

function BulletTracers:_ensureFolder()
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
    f.Name = "AuditBulletTracers"
    f.Parent = parent
    self._folder = f
    return f
end

function BulletTracers:_drawLine(origin, endPos)
    local cfg = self:_cfg()
    if not cfg or not self:_enabled() then
        return
    end
    local now = os.clock()
    if now - self._lastDraw < 0.008 then
        return
    end
    self._lastDraw = now

    if typeof(origin) ~= "Vector3" or typeof(endPos) ~= "Vector3" then
        return
    end
    local dist = (endPos - origin).Magnitude
    if dist < 0.25 then
        return
    end

    local duration = math.clamp(cfg.tracerDuration or 0.45, 0.05, 3)
    local thickness = math.clamp(cfg.tracerThickness or 0.14, 0.06, 0.5)
    local color = cfg.tracerColor or Color3.fromRGB(120, 220, 255)

    local folder = self:_ensureFolder()
    local mid = origin + (endPos - origin) * 0.5
    local part = Instance.new("Part")
    part.Name = "TracerLine"
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Material = Enum.Material.Neon
    part.Color = color
    part.Size = Vector3.new(thickness, thickness, dist)
    part.CFrame = CFrame.lookAt(mid, endPos)
    part.Transparency = 0.1
    part.Parent = folder

    local cam = workspace.CurrentCamera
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
            ln.Thickness = math.clamp(cfg.tracerLineThickness or 2, 1, 6)
            ln.Color = color
            ln.Visible = true
            task.delay(duration, function()
                pcall(function()
                    ln:Remove()
                end)
            end)
        end
    end

    game:GetService("Debris"):AddItem(part, duration)
end

function BulletTracers:_onServerShot(...)
    if not self:_enabled() then
        return
    end
    local ShotSegment = self.app.shotSegment
    if not ShotSegment or not ShotSegment.fromArgs then
        return
    end
    local segments = ShotSegment.fromArgs(...)
    for _, seg in ipairs(segments) do
        if seg and seg.origin and seg["end"] then
            self:_drawLine(seg.origin, seg["end"])
        end
    end
end

function BulletTracers:start()
    self:stop()
    if not self:_enabled() then
        return
    end
    self:_ensureFolder()
    local profile = self.app.placeProfile
    if profile and profile.connectServerShotFx then
        local h = profile.connectServerShotFx(function(...)
            self:_onServerShot(...)
        end)
        if h then
            self._conns[#self._conns + 1] = h
        end
    end
end

function BulletTracers:stop()
    for _, h in ipairs(self._conns) do
        pcall(function()
            if h.Disconnect then
                h:Disconnect()
            end
        end)
    end
    self._conns = {}
    if self._folder then
        pcall(function()
            self._folder:ClearAllChildren()
        end)
    end
end

return BulletTracers