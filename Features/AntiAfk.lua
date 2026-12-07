local AntiAfk = {}
AntiAfk.__index = AntiAfk

function AntiAfk.new(app)
    return setmetatable({ app = app, _idleConn = nil }, AntiAfk)
end

function AntiAfk:start()
    self:stop()
    local cfg = self.app.config.player
    if not cfg or not cfg.antiAfk then
        return
    end
    local player = self.app.localPlayer
    if not player then
        return
    end
    self._idleConn = player.Idle:Connect(function()
        local vu = game:GetService("VirtualUser")
        pcall(function()
            vu:CaptureController()
            vu:ClickButton2(Vector2.new(0, 0))
        end)
    end)
end

function AntiAfk:stop()
    if self._idleConn then
        self._idleConn:Disconnect()
        self._idleConn = nil
    end
end

return AntiAfk