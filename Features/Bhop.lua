local UserInputService = game:GetService("UserInputService")

local Bhop = {}
Bhop.__index = Bhop

function Bhop.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
    }, Bhop)
end

function Bhop:_tick()
    local cfg = self.app.config.movement
    if not cfg or not cfg.bhop then
        return
    end
    if not UserInputService:IsKeyDown(Enum.KeyCode.Space) then
        return
    end
    local lp = self.app.localPlayer
    local char = lp and lp.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then
        return
    end
    local st = hum:GetState()
    if st == Enum.HumanoidStateType.Landed or st == Enum.HumanoidStateType.Running then
        hum.Jump = true
    end
end

function Bhop:start()
    self:stop()
    self._conn = self.app.services.RunService.Heartbeat:Connect(function()
        self:_tick()
    end)
end

function Bhop:stop()
    if self._conn then
        self._conn:Disconnect()
        self._conn = nil
    end
end

return Bhop