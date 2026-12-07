local FovChanger = {}
FovChanger.__index = FovChanger

function FovChanger.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
        _baseFov = nil,
    }, FovChanger)
end

function FovChanger:_cfg()
    return self.app.config.camera
end

function FovChanger:start()
    self:stop()
    local cfg = self:_cfg()
    if not cfg or not cfg.fovEnabled then
        return
    end
    local cam = workspace.CurrentCamera
    if cam and self._baseFov == nil then
        self._baseFov = cam.FieldOfView
    end
    self._conn = self.app.services.RunService.RenderStepped:Connect(function()
        local c = self:_cfg()
        if not c or not c.fovEnabled then
            return
        end
        local camera = workspace.CurrentCamera
        if not camera then
            return
        end
        local goal = math.clamp(c.fov or 70, 40, 120)
        if math.abs(camera.FieldOfView - goal) > 0.05 then
            camera.FieldOfView = goal
        end
    end)
end

function FovChanger:stop()
    if self._conn then
        self._conn:Disconnect()
        self._conn = nil
    end
    local cam = workspace.CurrentCamera
    if cam and self._baseFov then
        cam.FieldOfView = self._baseFov
    end
    self._baseFov = nil
end

return FovChanger