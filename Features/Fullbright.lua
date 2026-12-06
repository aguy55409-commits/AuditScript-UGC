local Fullbright = {}
Fullbright.__index = Fullbright

function Fullbright.new(app)
    return setmetatable({
        app = app,
        _saved = nil,
    }, Fullbright)
end

function Fullbright:_lighting()
    return self.app.services.Lighting or game:GetService("Lighting")
end

function Fullbright:_save()
    if self._saved then
        return
    end
    local L = self:_lighting()
    self._saved = {
        Brightness = L.Brightness,
        Ambient = L.Ambient,
        OutdoorAmbient = L.OutdoorAmbient,
        ClockTime = L.ClockTime,
    }
end

function Fullbright:_restore()
    if not self._saved then
        return
    end
    local L = self:_lighting()
    L.Brightness = self._saved.Brightness
    L.Ambient = self._saved.Ambient
    L.OutdoorAmbient = self._saved.OutdoorAmbient
    L.ClockTime = self._saved.ClockTime
    self._saved = nil
end

function Fullbright:start()
    self:_save()
    local L = self:_lighting()
    L.Brightness = 2
    L.Ambient = Color3.fromRGB(255, 255, 255)
    L.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
    L.ClockTime = 14
end

function Fullbright:stop()
    self:_restore()
end

return Fullbright