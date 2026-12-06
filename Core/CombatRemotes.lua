--[[ Patch combat Fire payloads — Remotes.Fire:FireServer and Chrono Sender. ]]

local CombatRemotes = {
    _restores = {},
    _listeners = {},
}

local function auditRequire(moduleScript)
    local req = (getgenv and getgenv().AUDIT_REQUIRE) or require
    return req(moduleScript)
end

local function isFirePayload(arg)
    return type(arg) == "table"
        and type(arg.weaponId) == "string"
        and typeof(arg.aimDir) == "Vector3"
        and typeof(arg.origin) == "Vector3"
end

local function fireRemoteInstance()
    local RS = game:GetService("ReplicatedStorage")
    local remotes = RS:FindFirstChild("Remotes")
    local direct = remotes and remotes:FindFirstChild("Fire")
    if direct and direct:IsA("RemoteEvent") then
        return direct
    end
    local shared = RS:FindFirstChild("Shared")
    if shared then
        local ok, remote = pcall(function()
            return auditRequire(shared.Net).event("Fire")
        end)
        if ok and remote and remote:IsA("RemoteEvent") then
            return remote
        end
    end
    return nil
end

function CombatRemotes.combatPatchEnabled()
    local audit = getgenv().BetaAudit
    local cfg = audit and audit.config and audit.config.aim
    if not cfg then
        return false
    end
    return cfg.wallbang == true or cfg.silentAim == true or cfg.noSpread == true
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
    for i = 1, #args do
        if isFirePayload(args[i]) then
            local batch = { args[i] }
            local pp = audit.placeProfile
            if pp and pp.patchFirePayload then
                pp.patchFirePayload(batch)
            end
            args[i] = batch[1]
        end
    end
end

local function dispatchFireArgs(args)
    CombatRemotes.patchOutgoingArgs(args)
    local profile = getgenv().BetaAudit and getgenv().BetaAudit.placeProfile
    if profile then
        profile._lastFireArgs = args
        profile._pendingWallbang = nil
        profile._pendingSilentAim = nil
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

function CombatRemotes.install()
    if #CombatRemotes._restores > 0 then
        return true
    end

    local hm = hookmetamethod or (getgenv and getgenv().hookmetamethod)
    local gnm = getnamecallmethod
    if type(hm) == "function" and type(gnm) == "function" then
        local oldNc
        oldNc = hm(game, "__namecall", function(self, ...)
            if CombatRemotes.combatPatchEnabled() and gnm() == "FireServer" and self:IsA("RemoteEvent") then
                if self.Name == "Fire" or isFirePayload(select(1, ...)) then
                    local args = { ... }
                    dispatchFireArgs(args)
                    return oldNc(self, table.unpack(args))
                end
            end
            return oldNc(self, ...)
        end)
        table.insert(CombatRemotes._restores, function()
            pcall(hm, game, "__namecall", oldNc)
        end)
    end

    local remote = fireRemoteInstance()
    local hf = hookfunction or (getgenv and getgenv().hookfunction)
    if remote and type(hf) == "function" and type(remote.FireServer) == "function" then
        local oldFs
        oldFs = hf(remote.FireServer, function(self, ...)
            local args = { ... }
            if self == remote or (self and self.Name == "Fire") then
                dispatchFireArgs(args)
                return oldFs(self, table.unpack(args))
            end
            return oldFs(self, ...)
        end)
        table.insert(CombatRemotes._restores, function()
            pcall(hf, remote.FireServer, oldFs)
        end)
    end

    pcall(function()
        local pkgs = game:GetService("ReplicatedStorage"):FindFirstChild("Packages")
        local index = pkgs and pkgs:FindFirstChild("_Index")
        if not index then
            return
        end
        for _, entry in ipairs(index:GetChildren()) do
            if not string.find(entry.Name, "chrono", 1, true) then
                continue
            end
            local chrono = entry:FindFirstChild("chrono")
            local client = chrono and chrono:FindFirstChild("Client")
            local senderMod = client and client:FindFirstChild("Sender")
            if not senderMod or not senderMod:IsA("ModuleScript") then
                continue
            end
            local Sender = auditRequire(senderMod)
            if type(Sender) ~= "table" then
                continue
            end
            for name, fn in pairs(Sender) do
                if type(name) == "string" and type(fn) == "function" then
                    local ln = string.lower(name)
                    if ln == "send" or ln == "fire" or ln == "push" or ln == "emit" or ln == "write" then
                        local _, restore = hookClosure(fn, function(old, ...)
                            local args = { ... }
                            for i = 1, #args do
                                if isFirePayload(args[i]) then
                                    local batch = { args[i] }
                                    dispatchFireArgs(batch)
                                    args[i] = batch[1]
                                end
                            end
                            return old(table.unpack(args))
                        end)
                        if restore then
                            table.insert(CombatRemotes._restores, restore)
                        end
                    end
                end
            end
        end
    end)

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
end

function CombatRemotes.sync()
    if CombatRemotes.hookNeeded() then
        CombatRemotes.install()
    else
        CombatRemotes.uninstall()
    end
end

return CombatRemotes