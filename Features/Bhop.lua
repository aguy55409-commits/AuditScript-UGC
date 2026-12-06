local UserInputService = game:GetService("UserInputService")

local Bhop = {}
Bhop.__index = Bhop

local SPACE = Enum.KeyCode.Space

function Bhop.new(app)
    return setmetatable({
        app = app,
        _heartbeat = nil,
        _spawnConn = nil,
        _stateConn = nil,
        _walkConn = nil,
        _char = nil,
        _hum = nil,
        _root = nil,
        _baseWalk = nil,
    }, Bhop)
end

function Bhop:_spaceHeld()
    return UserInputService:IsKeyDown(SPACE)
end

function Bhop:_movementCfg()
    return self.app.config.movement
end

function Bhop:_active()
    local cfg = self:_movementCfg()
    return cfg and (cfg.bhop or cfg.noLandSlow)
end

function Bhop:_unbindCharacter()
    if self._stateConn then
        self._stateConn:Disconnect()
        self._stateConn = nil
    end
    if self._walkConn then
        self._walkConn:Disconnect()
        self._walkConn = nil
    end
    self._char = nil
    self._hum = nil
    self._root = nil
    self._baseWalk = nil
end

function Bhop:_queueJump(hum)
    if not hum or hum.Health <= 0 then
        return
    end
    hum.Jump = true
    pcall(function()
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
    end)
end

function Bhop:_onHumanoidState(_old, new)
    local cfg = self:_movementCfg()
    if not cfg then
        return
    end
    local hum = self._hum
    local root = self._root
    if cfg.noLandSlow and hum and new == Enum.HumanoidStateType.Landed then
        if self._baseWalk then
            hum.WalkSpeed = self._baseWalk
        end
        if root then
            local v = root.AssemblyLinearVelocity
            local humState = hum:GetState()
            if humState == Enum.HumanoidStateType.Landed or humState == Enum.HumanoidStateType.Running then
                root.AssemblyLinearVelocity = Vector3.new(v.X, math.max(v.Y, 0), v.Z)
            end
        end
    end
    if cfg.bhop and self:_spaceHeld() and hum then
        if new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running then
            task.defer(function()
                if self:_spaceHeld() and self._hum == hum then
                    self:_queueJump(hum)
                end
            end)
        end
    end
end

function Bhop:_bindCharacter(char)
    self:_unbindCharacter()
    if not char then
        return
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    if not hum then
        hum = char:WaitForChild("Humanoid", 8)
    end
    if not hum then
        return
    end
    self._char = char
    self._hum = hum
    self._root = root or char:FindFirstChild("HumanoidRootPart")
    self._baseWalk = hum.WalkSpeed

    self._stateConn = hum.StateChanged:Connect(function(old, new)
        self:_onHumanoidState(old, new)
    end)

    if self:_movementCfg() and self:_movementCfg().noLandSlow then
        self._walkConn = hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
            local cfg = self:_movementCfg()
            if not cfg or not cfg.noLandSlow or not self._baseWalk then
                return
            end
            if hum.WalkSpeed < self._baseWalk * 0.98 then
                hum.WalkSpeed = self._baseWalk
            elseif hum.WalkSpeed > self._baseWalk then
                self._baseWalk = hum.WalkSpeed
            end
        end)
    end
end

function Bhop:_tick()
    if not self:_active() then
        return
    end
    local cfg = self:_movementCfg()
    local hum = self._hum
    if not hum or hum.Health <= 0 then
        return
    end
    if hum.WalkSpeed > (self._baseWalk or 0) then
        self._baseWalk = hum.WalkSpeed
    end
    if cfg.noLandSlow and self._baseWalk and hum.WalkSpeed < self._baseWalk * 0.98 then
        hum.WalkSpeed = self._baseWalk
    end
    if not cfg.bhop or not self:_spaceHeld() then
        return
    end
    local st = hum:GetState()
    local grounded = st == Enum.HumanoidStateType.Landed
        or st == Enum.HumanoidStateType.Running
        or hum.FloorMaterial ~= Enum.Material.Air
    if grounded then
        self:_queueJump(hum)
    end
end

function Bhop:start()
    self:stop()
    local lp = self.app.localPlayer or self.app.services.Players.LocalPlayer
    self:_bindCharacter(lp and lp.Character)
    self._spawnConn = lp.CharacterAdded:Connect(function(char)
        task.wait(0.15)
        self:_bindCharacter(char)
    end)
    self._heartbeat = self.app.services.RunService.Heartbeat:Connect(function()
        self:_tick()
    end)
end

function Bhop:stop()
    if self._heartbeat then
        self._heartbeat:Disconnect()
        self._heartbeat = nil
    end
    if self._spawnConn then
        self._spawnConn:Disconnect()
        self._spawnConn = nil
    end
    self:_unbindCharacter()
end

return Bhop