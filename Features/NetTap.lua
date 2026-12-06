local NetTap = {}
NetTap.__index = NetTap

function NetTap.new(app)
    return setmetatable({
        app = app,
        _restore = nil,
    }, NetTap)
end

function NetTap:start()
    self:stop()
    local cfg = self.app.config.network
    if not cfg or not cfg.logSharedNet then
        return
    end
    local profile = self.app.placeProfile
    if profile._installNetHooks then
        profile._installNetHooks()
    end

    local RS = self.app.services.ReplicatedStorage
    local Shared = RS:FindFirstChild("Shared")
    if not Shared then
        return
    end
    local NetNames = require(Shared.NetNames)
    local idToName = {}
    for id, name in pairs(NetNames) do
        idToName[id] = name
    end

    local filter = string.lower(cfg.sharedNetFilter or "")
    local function match(name)
        if filter == "" then
            return true
        end
        return string.find(string.lower(name or ""), filter, 1, true) ~= nil
    end

    local profile = self.app.placeProfile
    if not profile.addNetEventListener then
        return
    end
    self._listener = profile.addNetEventListener(function(netId)
        local name = idToName[netId] or tostring(netId)
        if match(name) then
            self.app.report:add("Net.event", name)
        end
    end)
    self._restore = function()
        if self._listener then
            pcall(function()
                self._listener:Disconnect()
            end)
            self._listener = nil
        end
    end
    self.app.report:add("Network", "Shared.Net.event tap armed")
end

function NetTap:stop()
    if self._restore then
        pcall(self._restore)
        self._restore = nil
    end
end

return NetTap