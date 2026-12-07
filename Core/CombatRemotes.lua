--[[ Patch combat Fire payloads on Remotes.Fire:FireServer (__namecall + lazy direct hook). ]]

local FirePayloadUtil = nil

local CombatRemotes = {
    _restores = {},
    _listeners = {},
    _remotesChildConn = nil,
}

local function auditRequire(moduleScript)
    local req = (getgenv and getgenv().AUDIT_REQUIRE) or require
    return req(moduleScript)
end

local function payloadUtil()
    if FirePayloadUtil then
        return FirePayloadUtil
    end
    local audit = getgenv().BetaAudit
    if audit and audit.firePayloadUtil then
        FirePayloadUtil = audit.firePayloadUtil
        return FirePayloadUtil
    end
    return nil
end

local function isFirePayload(arg)
    local util = payloadUtil()
    if util and util.looksLikePayload then
        return util.looksLikePayload(arg)
    end
    return false
end

local function isFireRemote(self)
    if not self then
        return false
    end
    if typeof(self) == "Instance" and self:IsA("RemoteEvent") and self.Name == "Fire" then
        return true
    end
    local direct = findFireRemote()
    return direct ~= nil and self == direct
end

local function argsNeedFirePatch(args)
    if type(args) ~= "table" then
        return false
    end
    local util = payloadUtil()
    if util and util.collectFromArgs then
        return #util.collectFromArgs(args) > 0
    end
    for i = 1, #args do
        if isFirePayload(args[i]) then
            return true
        end
    end
    return false
end

local function findFireRemote()
    local RS = game:GetService("ReplicatedStorage")
    local remotes = RS:FindFirstChild("Remotes")
    local direct = remotes and remotes:FindFirstChild("Fire")
    if direct and direct:IsA("RemoteEvent") then
        return direct
    end
    return nil
end

function CombatRemotes.combatPatchEnabled()
    local audit = getgenv().BetaAudit
    local cfg = audit and audit.config and audit.config.aim
    if not cfg then
        return false
    end
    if cfg.silentAim == true then
        return true
    end
    if cfg.backtrack == true and cfg.backtrackAim ~= false then
        return true
    end
    if cfg.autoShoot == true then
        return true
    end
    return false
end

function CombatRemotes.hookNeeded()
    if CombatRemotes.combatPatchEnabled() then
        return true
    end
    for _, listener in ipairs(CombatRemotes._listeners) do
        if listener then
            return true
        end
    end
    return false
end

function CombatRemotes.addFireListener(callback)
    table.insert(CombatRemotes._listeners, callback)
    local idx = #CombatRemotes._listeners
    CombatRemotes.sync()
    return {
        Disconnect = function()
            CombatRemotes._listeners[idx] = nil
            CombatRemotes.sync()
        end,
    }
end

function CombatRemotes.patchOutgoingArgs(args)
    local audit = getgenv().BetaAudit
    if not audit or not CombatRemotes.combatPatchEnabled() then
        return
    end
    local pp = audit.placeProfile
    if not pp or not pp.patchFirePayload then
        return
    end
    pp.patchFirePayload(args)
end

local function cacheReloadFromNamecall(self, method, args)
    if method ~= "FireServer" or not self or not self.Name then
        return
    end
    if self.Name ~= "Reload" then
        return
    end
    local profile = getgenv().BetaAudit and getgenv().BetaAudit.placeProfile
    if profile and type(args) == "table" then
        profile._lastReloadArgs = args
    end
end

local function dispatchFireArgs(args)
    CombatRemotes.patchOutgoingArgs(args)
    local profile = getgenv().BetaAudit and getgenv().BetaAudit.placeProfile
    if profile then
        profile._lastFireArgs = args
    end
    for _, listener in ipairs(CombatRemotes._listeners) do
        pcall(listener, args)
    end
end

local function hookClosure(orig, handler)
    local hu = getgenv().BetaAudit and getgenv().BetaAudit.hookUtil
    if hu and hu.hookClosure then
        return hu.hookClosure(orig, handler)
    end
    local hf = hookfunction or (getgenv and getgenv().hookfunction)
    if type(hf) ~= "function" or type(orig) ~= "function" then
        return nil, nil
    end
    local old
    old = hf(orig, function(...)
        return handler(old, ...)
    end)
    return old, function()
        pcall(hf, orig, old)
    end
end

local function installNetEventFireWrapper()
    if CombatRemotes._netEventRestore then
        return true
    end
    local RS = game:GetService("ReplicatedStorage")
    local shared = RS:FindFirstChild("Shared")
    if not shared then
        return false
    end
    local okNet, Net = pcall(auditRequire, shared.Net)
    local okNames, NetNames = pcall(auditRequire, shared.NetNames)
    if not okNet or type(Net.event) ~= "function" then
        return false
    end
    local fireId = nil
    if okNames and type(NetNames) == "table" then
        for id, name in pairs(NetNames) do
            if name == "Fire" then
                fireId = id
                break
            end
        end
    end
    local trueEvent = Net.event
    local hf = hookfunction or (getgenv and getgenv().hookfunction)

    local function isFireId(id)
        if fireId ~= nil and id == fireId then
            return true
        end
        return id == "Fire"
    end

    local function wrapRemoteFireServer(remote)
        if type(remote) ~= "table" and typeof(remote) ~= "Instance" then
            return
        end
        if type(remote.FireServer) ~= "function" or not hf then
            return
        end
        if CombatRemotes._wrappedFireRemotes and CombatRemotes._wrappedFireRemotes[remote] then
            return
        end
        CombatRemotes._wrappedFireRemotes = CombatRemotes._wrappedFireRemotes or {}
        local origFs = remote.FireServer
        local oldFs
        oldFs = hf(origFs, function(self, ...)
            local args = { ... }
            if CombatRemotes.combatPatchEnabled() then
                dispatchFireArgs(args)
            end
            return oldFs(self, table.unpack(args))
        end)
        CombatRemotes._wrappedFireRemotes[remote] = true
        table.insert(CombatRemotes._restores, function()
            pcall(hf, origFs, oldFs)
            if CombatRemotes._wrappedFireRemotes then
                CombatRemotes._wrappedFireRemotes[remote] = nil
            end
        end)
    end

    local restoreEvent
    if type(trueEvent) == "function" then
        local _, restoreEv = hookClosure(trueEvent, function(old, id, ...)
            local remote = old(id, ...)
            if isFireId(id) and remote then
                wrapRemoteFireServer(remote)
            end
            return remote
        end)
        restoreEvent = restoreEv
    end
    if not restoreEvent then
        pcall(function()
            Net.event = function(id, ...)
                local remote = trueEvent(id, ...)
                if isFireId(id) and remote then
                    wrapRemoteFireServer(remote)
                end
                return remote
            end
        end)
        restoreEvent = function()
            pcall(function()
                Net.event = trueEvent
            end)
        end
    end

    CombatRemotes._netEventRestore = function()
        if restoreEvent then
            pcall(restoreEvent)
        end
        CombatRemotes._netEventRestore = nil
    end
    table.insert(CombatRemotes._restores, CombatRemotes._netEventRestore)

    pcall(function()
        local direct = findFireRemote()
        if direct then
            wrapRemoteFireServer(direct)
        end
        if fireId then
            local remote = trueEvent(fireId)
            wrapRemoteFireServer(remote)
        end
    end)
    return true
end

local function tryHookFireRemoteDirect()
    local remote = findFireRemote()
    local hf = hookfunction or (getgenv and getgenv().hookfunction)
    if not remote or type(hf) ~= "function" or type(remote.FireServer) ~= "function" then
        return false
    end
    if CombatRemotes._fireRemoteRestore then
        return true
    end
    local oldFs
    oldFs = hf(remote.FireServer, function(self, ...)
        local args = { ... }
        if CombatRemotes.combatPatchEnabled() then
            dispatchFireArgs(args)
        end
        return oldFs(self, table.unpack(args))
    end)
    CombatRemotes._fireRemoteRestore = function()
        pcall(hf, remote.FireServer, oldFs)
        CombatRemotes._fireRemoteRestore = nil
    end
    table.insert(CombatRemotes._restores, CombatRemotes._fireRemoteRestore)
    return true
end

local function ensureFireRemoteWatcher()
    if CombatRemotes._remotesChildConn then
        return
    end
    local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
    if not remotes then
        return
    end
    CombatRemotes._remotesChildConn = remotes.ChildAdded:Connect(function(child)
        if child.Name == "Fire" and child:IsA("RemoteEvent") then
            tryHookFireRemoteDirect()
        end
    end)
    table.insert(CombatRemotes._restores, function()
        if CombatRemotes._remotesChildConn then
            pcall(function()
                CombatRemotes._remotesChildConn:Disconnect()
            end)
            CombatRemotes._remotesChildConn = nil
        end
    end)
end

function CombatRemotes.install()
    if #CombatRemotes._restores > 0 then
        tryHookFireRemoteDirect()
        installNetEventFireWrapper()
        return true
    end

    local hm = hookmetamethod or (getgenv and getgenv().hookmetamethod)
    local gnm = getnamecallmethod
    if type(hm) == "function" and type(gnm) == "function" then
        local oldNc
        oldNc = hm(game, "__namecall", function(self, ...)
            if gnm() == "FireServer" and self:IsA("RemoteEvent") then
                local args = { ... }
                cacheReloadFromNamecall(self, "FireServer", args)
                if CombatRemotes.combatPatchEnabled() then
                    if isFireRemote(self) or argsNeedFirePatch(args) then
                        dispatchFireArgs(args)
                        return oldNc(self, table.unpack(args))
                    end
                end
            end
            return oldNc(self, ...)
        end)
        table.insert(CombatRemotes._restores, function()
            pcall(hm, game, "__namecall", oldNc)
        end)
    end

    tryHookFireRemoteDirect()
    installNetEventFireWrapper()
    ensureFireRemoteWatcher()

    if #CombatRemotes._restores == 0 then
        warn("[Audit] CombatRemotes: no Fire hooks installed (need hookmetamethod or hookfunction)")
        return false
    end
    return true
end

function CombatRemotes.uninstall()
    for i = #CombatRemotes._restores, 1, -1 do
        pcall(CombatRemotes._restores[i])
        CombatRemotes._restores[i] = nil
    end
    CombatRemotes._fireRemoteRestore = nil
end

function CombatRemotes.sync()
    if CombatRemotes.hookNeeded() then
        CombatRemotes.install()
    else
        CombatRemotes.uninstall()
    end
end

return CombatRemotes