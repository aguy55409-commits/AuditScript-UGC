local TracerAudit = {}
TracerAudit.__index = TracerAudit

function TracerAudit.new(app)
    return setmetatable({
        app = app,
        _shotConn = nil,
        _draw = {},
    }, TracerAudit)
end

function TracerAudit:drawTracer(origin, direction, length)
    local cfg = self.app.config.tracers
    if not cfg or not cfg.enabled or not Drawing then
        return
    end
    local cam = workspace.CurrentCamera
    if not cam then
        return
    end
    local endPos = origin + direction.Unit * (length or 500)
    local function w2s(v)
        local p, on = cam:WorldToViewportPoint(v)
        return Vector2.new(p.X, p.Y), on and p.Z > 0
    end
    local a, oa = w2s(origin)
    local b, ob = w2s(endPos)
    if not (oa and ob) then
        return
    end
    local ln = Drawing.new("Line")
    ln.From = a
    ln.To = b
    ln.Thickness = 2
    ln.Color = cfg.color or Color3.fromRGB(255, 220, 80)
    ln.Visible = true
    self._draw[#self._draw + 1] = ln
    self.app.report:add("Tracer", string.format("origin=%s dir=%s", tostring(origin), tostring(direction)))
    task.delay(cfg.duration or 0.35, function()
        pcall(function()
            ln:Remove()
        end)
    end)
end

function TracerAudit:start()
    self:stop()
    local profile = self.app.placeProfile
    if profile.onShotFired then
        self._shotConn = profile.onShotFired(function(origin, direction)
            self:drawTracer(origin, direction)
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
    for _, ln in ipairs(self._draw) do
        pcall(function()
            ln:Remove()
        end)
    end
    self._draw = {}
end

return TracerAudit