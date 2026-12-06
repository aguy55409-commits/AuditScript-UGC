local SkinAudit = {}
SkinAudit.__index = SkinAudit

function SkinAudit.new(app)
    return setmetatable({
        app = app,
        _conns = {},
    }, SkinAudit)
end

function SkinAudit:_snapshot(character)
    if not character then
        return ""
    end
    local parts = {}
    for _, inst in ipairs(character:GetChildren()) do
        if inst:IsA("Accessory") or inst:IsA("Shirt") or inst:IsA("Pants") or inst:IsA("CharacterMesh") then
            parts[#parts + 1] = inst.Name
        end
    end
    table.sort(parts)
    return table.concat(parts, ",")
end

function SkinAudit:start()
    self:stop()
    local cfg = self.app.config.skinAudit
    if not cfg or not cfg.enabled then
        return
    end
    local profile = self.app.placeProfile
    if profile.onSkinAction then
        self._skinConn = profile.onSkinAction(function(args)
            self.app.report:add("SkinAction", "Shared.Net SkinAction argc=" .. tostring(#args))
            if cfg.logToConsole then
                print("[SkinAudit] SkinAction", args[1])
            end
        end)
    end
    local remotes = self.app.services.ReplicatedStorage:FindFirstChild("Remotes")
    local skinState = remotes and remotes:FindFirstChild("SkinState")
    if skinState and skinState:IsA("RemoteEvent") then
        self._skinStateConn = skinState.OnClientEvent:Connect(function(...)
            local n = select("#", ...)
            self.app.report:add("SkinState", "remote args=" .. tostring(n))
        end)
    end
    local Players = self.app.services.Players
    for _, plr in ipairs(Players:GetPlayers()) do
        local function watch(char)
            if not char then
                return
            end
            local last = self:_snapshot(char)
            local conn = char.ChildAdded:Connect(function()
                local snap = self:_snapshot(char)
                if snap ~= last then
                    last = snap
                    local msg = plr.Name .. " appearance delta: " .. snap
                    self.app.report:add("Skin", msg)
                    if cfg.logToConsole then
                        print("[SkinAudit]", msg)
                    end
                end
            end)
            self._conns[#self._conns + 1] = conn
        end
        if plr.Character then
            watch(plr.Character)
        end
        local ca = plr.CharacterAdded:Connect(watch)
        self._conns[#self._conns + 1] = ca
    end
end

function SkinAudit:stop()
    if self._skinConn then
        pcall(function()
            self._skinConn:Disconnect()
        end)
        self._skinConn = nil
    end
    if self._skinStateConn then
        pcall(function()
            self._skinStateConn:Disconnect()
        end)
        self._skinStateConn = nil
    end
    for _, c in ipairs(self._conns) do
        pcall(function()
            c:Disconnect()
        end)
    end
    self._conns = {}
end

return SkinAudit