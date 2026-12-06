local ThirdPerson = {}
ThirdPerson.__index = ThirdPerson

function ThirdPerson.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
        _saved = nil,
    }, ThirdPerson)
end

function ThirdPerson:_save(lp, cam, hum)
    if self._saved then
        return
    end
    self._saved = {
        cameraType = cam.CameraType,
        cameraMode = lp.CameraMode,
        minZoom = lp.CameraMinZoomDistance,
        maxZoom = lp.CameraMaxZoomDistance,
        autoRotate = hum and hum.AutoRotate,
    }
end

function ThirdPerson:_restore(lp, cam, hum)
    if not self._saved then
        return
    end
    pcall(function()
        cam.CameraType = self._saved.cameraType or Enum.CameraType.Custom
        lp.CameraMode = self._saved.cameraMode or Enum.CameraMode.Classic
        lp.CameraMinZoomDistance = self._saved.minZoom or 0.5
        lp.CameraMaxZoomDistance = self._saved.maxZoom or 400
    end)
    if hum and self._saved.autoRotate ~= nil then
        hum.AutoRotate = self._saved.autoRotate
    end
    self._saved = nil
end

function ThirdPerson:start()
    self:stop()
    local lp = self.app.localPlayer or self.app.services.Players.LocalPlayer
    self._conn = self.app.services.RunService.RenderStepped:Connect(function()
        local cfg = self.app.config.camera
        if not cfg or not cfg.forceThirdPerson then
            return
        end
        local cam = workspace.CurrentCamera
        local char = lp and lp.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not cam or not hum or not root then
            return
        end
        self:_save(lp, cam, hum)
        hum.AutoRotate = true
        cam.CameraType = Enum.CameraType.Scriptable

        local dist = cfg.thirdPersonDistance or 12
        local hip = hum.HipHeight + (cfg.shoulderHeight or 1.25)
        local pivot = root.Position + Vector3.new(0, hip, 0)
        local look = cam.CFrame.LookVector
        local flat = Vector3.new(look.X, 0, look.Z)
        if flat.Magnitude < 0.05 then
            flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
        end
        if flat.Magnitude < 0.05 then
            flat = Vector3.new(0, 0, -1)
        end
        flat = flat.Unit
        local camPos = pivot - flat * dist + Vector3.new(0, cfg.elevation or 0.35, 0)
        cam.CFrame = CFrame.lookAt(camPos, pivot)
    end)
end

function ThirdPerson:stop()
    if self._conn then
        self._conn:Disconnect()
        self._conn = nil
    end
    local lp = self.app.localPlayer or self.app.services.Players.LocalPlayer
    local cam = workspace.CurrentCamera
    local hum = lp and lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
    if lp and cam then
        self:_restore(lp, cam, hum)
    end
end

return ThirdPerson