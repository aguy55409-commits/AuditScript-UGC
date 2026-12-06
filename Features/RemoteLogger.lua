local RemoteLogger = {}
RemoteLogger.__index = RemoteLogger

function RemoteLogger.new(app)
    return setmetatable({
        app = app,
        _hooks = {},
    }, RemoteLogger)
end

function RemoteLogger:_matches(name)
    local cfg = self.app.config.network
    local f = cfg and cfg.nameFilter or ""
    if f == "" then
        return true
    end
    return string.find(string.lower(name), string.lower(f), 1, true) ~= nil
end

function RemoteLogger:_log(kind, name, detail)
    local cfg = self.app.config.network
    if not cfg or not cfg.logRemotes then
        return
    end
    if not self:_matches(name) then
        return
    end
    self.app.report:add("Remote", kind .. " " .. name .. (detail and (" " .. detail) or ""))
end

function RemoteLogger:start()
    self:stop()
    local cfg = self.app.config.network
    if not cfg or not cfg.logRemotes then
        return
    end

    local function hookRemote(inst)
        if not inst:IsA("RemoteEvent") and not inst:IsA("RemoteFunction") then
            return
        end
        if inst:GetAttribute("AuditHooked") then
            return
        end
        inst:SetAttribute("AuditHooked", true)
        local name = inst:GetFullName()
        if inst:IsA("RemoteEvent") then
            local conn = inst.OnClientEvent:Connect(function(...)
                local n = select("#", ...)
                self:_log("Event<=", name, "args=" .. tostring(n))
            end)
            self._hooks[#self._hooks + 1] = conn
        end
    end

    for _, d in ipairs({ self.app.services.ReplicatedStorage, game:GetService("ReplicatedStorage") }) do
        for _, desc in ipairs(d:GetDescendants()) do
            hookRemote(desc)
        end
    end
    self.app.report:add("Network", "Remote logger armed (client events only)")
end

function RemoteLogger:stop()
    for _, c in ipairs(self._hooks) do
        pcall(function()
            c:Disconnect()
        end)
    end
    self._hooks = {}
end

return RemoteLogger